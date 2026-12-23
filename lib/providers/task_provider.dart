import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../main.dart';
import '../models/focus_completion_event.dart';
import '../models/quadrant_enum.dart';
import '../models/task_models.dart';
import 'focus_history_provider.dart';
import '../services/hive_service.dart';
import '../services/notification_service.dart';
import '../services/task_attachment_service.dart';
import '../services/task_image_service.dart';

// Main provider for all tasks
final taskProvider = StateNotifierProvider<TaskNotifier, List<Task>>((ref) {
  final hiveService = ref.read(hiveServiceProvider);
  return TaskNotifier(hiveService, ref);
});

class TaskNotifier extends StateNotifier<List<Task>> {
  final HiveService _hiveService;
  final Ref _ref;
  bool _isLoading = false;

  TaskNotifier(this._hiveService, this._ref) : super([]) {
    _loadTasks(syncNotifications: true);
  }

  Future<void> _loadTasks({bool syncNotifications = false}) async {
    if (_isLoading) return;
    _isLoading = true;

    try {
      final tasks = await _hiveService.getAllTasks();
      state = tasks;
      if (syncNotifications) {
        unawaited(_syncAllTaskNotifications(tasks));
      }
    } catch (e) {
      debugPrint('Error loading tasks: $e');
      state = [];
    } finally {
      _isLoading = false;
    }
  }

  // Adds a new task
  Future<void> addTask({
    required String title,
    String? notes,
    required Quadrant quadrant,
    DateTime? dueDate,
    List<String> imagePaths = const [],
    List<String> attachmentPaths = const [],
  }) async {
    final task = Task(
      id: const Uuid().v4(),
      title: title,
      notes: notes,
      quadrant: quadrant,
      dueDate: dueDate,
      imagePaths: imagePaths,
      attachmentPaths: attachmentPaths,
    );
    await _hiveService.addTask(task);
    unawaited(_syncTaskNotification(task));
    await _loadTasks();
  }

  // Updates an existing task
  Future<void> updateTask(Task updatedTask) async {
    final taskIndex = state.indexWhere((task) => task.id == updatedTask.id);
    List<String> removedImages = const [];
    List<String> removedAttachments = const [];
    if (taskIndex != -1) {
      // Existing task
      final previous = state[taskIndex];
      final nextImages = updatedTask.imagePaths.toSet();
      removedImages = previous.imagePaths
          .where((p) => !nextImages.contains(p))
          .toList();
      final nextAttachments = updatedTask.attachmentPaths.toSet();
      removedAttachments = previous.attachmentPaths
          .where((p) => !nextAttachments.contains(p))
          .toList();
      final persisted = updatedTask.copyWith(updatedAt: DateTime.now());
      await _hiveService.updateTask(persisted);
      unawaited(_syncTaskNotification(persisted));
    } else {
      // New task
      await _hiveService.addTask(updatedTask);
      unawaited(_syncTaskNotification(updatedTask));
    }
    await _loadTasks();
    if (removedImages.isNotEmpty) {
      await TaskImageService.instance.deleteImages(removedImages);
    }
    if (removedAttachments.isNotEmpty) {
      await TaskAttachmentService.instance.deleteAttachments(
        removedAttachments,
      );
    }
  }

  Future<void> _syncAllTaskNotifications(List<Task> tasks) async {
    for (final task in tasks) {
      if (!task.isCompleted &&
          task.dueDate != null &&
          task.dueDate!.isAfter(DateTime.now())) {
        await _syncTaskNotification(task);
      }
    }
  }

  Future<void> _syncTaskNotification(Task task) async {
    try {
      final service = NotificationService();
      if (!service.isSupported) return;
      final id = service.notificationIdForTask(task.id);
      if (task.isCompleted || task.dueDate == null) {
        await service.cancelNotification(id);
        return;
      }
      if (task.dueDate!.isAfter(DateTime.now())) {
        await service.scheduleNotification(
          id: id,
          title: '任务到期提醒',
          body: '「${task.title}」已到期，请及时处理',
          scheduledDate: task.dueDate!,
          payload: task.id,
        );
      }
    } catch (_) {
      // Ignore in environments/tests where native notifications are unavailable.
    }
  }

  Future<void> _cancelTaskNotification(String taskId) async {
    try {
      final service = NotificationService();
      if (!service.isSupported) return;
      await service.cancelNotification(service.notificationIdForTask(taskId));
    } catch (_) {
      // Ignore in environments/tests where native notifications are unavailable.
    }
  }

  // Deletes a task
  Future<void> deleteTask(String taskId) async {
    final existing = state.where((task) => task.id == taskId).toList();
    state = state.where((task) => task.id != taskId).toList();

    try {
      await _hiveService.deleteTask(taskId);
      unawaited(_cancelTaskNotification(taskId));
      if (existing.isNotEmpty) {
        if (existing.first.imagePaths.isNotEmpty) {
          await TaskImageService.instance.deleteImages(
            existing.first.imagePaths,
          );
        }
        if (existing.first.attachmentPaths.isNotEmpty) {
          await TaskAttachmentService.instance.deleteAttachments(
            existing.first.attachmentPaths,
          );
        }
      }
    } catch (e) {
      await _loadTasks();
    }
  }

  // Optimistically removes from state without touching Hive (for undo delete)
  void removeFromState(String taskId) {
    state = state.where((task) => task.id != taskId).toList();
  }

  // Restores a task back to state and Hive (undo delete)
  Future<void> restoreTask(Task task) async {
    await _hiveService.addTask(task);
    unawaited(_syncTaskNotification(task));
    await _loadTasks();
  }

  // Permanently deletes from Hive after undo window expires
  Future<void> commitDelete(String taskId) async {
    try {
      final all = await _hiveService.getAllTasks();
      final match = all.where((t) => t.id == taskId).toList();
      await _hiveService.deleteTask(taskId);
      unawaited(_cancelTaskNotification(taskId));
      if (match.isNotEmpty) {
        if (match.first.imagePaths.isNotEmpty) {
          await TaskImageService.instance.deleteImages(match.first.imagePaths);
        }
        if (match.first.attachmentPaths.isNotEmpty) {
          await TaskAttachmentService.instance.deleteAttachments(
            match.first.attachmentPaths,
          );
        }
      }
    } catch (e) {
      await _loadTasks();
    }
  }

  // Clear completed tasks
  Future<void> clearCompletedTasks() async {
    // Get all completed tasks
    final completedTasks = state.where((task) => task.isCompleted).toList();

    // Delete each from Hive
    for (final task in completedTasks) {
      await _hiveService.deleteTask(task.id);
      unawaited(_cancelTaskNotification(task.id));
      if (task.imagePaths.isNotEmpty) {
        await TaskImageService.instance.deleteImages(task.imagePaths);
      }
      if (task.attachmentPaths.isNotEmpty) {
        await TaskAttachmentService.instance.deleteAttachments(
          task.attachmentPaths,
        );
      }
    }

    // Reload tasks
    await _loadTasks();
  }

  // Toggle task completion
  Future<void> toggleTaskCompletion(String taskId) async {
    final taskIndex = state.indexWhere((task) => task.id == taskId);
    if (taskIndex != -1) {
      await setTaskCompletion(taskId, !state[taskIndex].isCompleted);
    }
  }

  Future<void> setTaskCompletion(String taskId, bool completed) async {
    final taskIndex = state.indexWhere((task) => task.id == taskId);
    if (taskIndex != -1) {
      final currentTask = state[taskIndex];
      if (currentTask.isCompleted == completed) {
        return;
      }

      final updatedAt = DateTime.now();
      final updatedTask = currentTask.copyWith(
        isCompleted: completed,
        updatedAt: updatedAt,
      );
      final newState = List<Task>.from(state);
      newState[taskIndex] = updatedTask;
      state = newState;

      await _hiveService.updateTask(updatedTask);

      final historyNotifier = _ref.read(focusHistoryProvider.notifier);
      if (completed) {
        unawaited(_cancelTaskNotification(updatedTask.id));
        await historyNotifier.addEvent(
          FocusCompletionEvent(
            id: '${updatedTask.id}_${updatedAt.millisecondsSinceEpoch}',
            taskId: updatedTask.id,
            completedAt: updatedAt,
            quadrantAtCompletion: updatedTask.quadrant,
            titleSnapshot: updatedTask.title,
          ),
        );
      } else {
        unawaited(_syncTaskNotification(updatedTask));
        await historyNotifier.removeLatestForTask(updatedTask.id);
      }
    }
  }

  // Move task to a different quadrant
  Future<void> moveTaskToQuadrant(String taskId, Quadrant newQuadrant) async {
    final taskIndex = state.indexWhere((task) => task.id == taskId);
    if (taskIndex != -1) {
      final task = state[taskIndex];
      final updatedTask = task.copyWith(
        quadrant: newQuadrant,
        updatedAt: DateTime.now(),
      );
      await _hiveService.updateTask(updatedTask);
      await _loadTasks();
    }
  }
}
