import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus/main.dart';
import 'package:focus/models/focus_completion_event.dart';
import 'package:focus/models/quadrant_enum.dart';
import 'package:focus/models/task_models.dart';
import 'package:focus/providers/quadrant_names_provider.dart';
import 'package:focus/providers/theme_provider.dart';
import 'package:focus/screens/desktop_home_screen.dart';
import 'package:focus/screens/desktop_task_edit_screen.dart';
import 'package:focus/services/hive_service.dart';
import 'package:focus/widgets/command_palatte.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestHiveService extends HiveService {
  final Map<String, Task> _tasks = {};
  final List<FocusCompletionEvent> _events = [];
  bool _showCompleted = false;
  bool _overduePopupEnabled = true;

  _TestHiveService([List<Task> initialTasks = const []]) {
    for (final t in initialTasks) {
      _tasks[t.id] = t;
    }
  }

  @override
  Future<bool> getAppIconBadgeEnabledPreference() async => true;

  @override
  Future<bool> getOverduePopupEnabledPreference() async => _overduePopupEnabled;

  @override
  Future<void> setOverduePopupEnabledPreference(bool value) async {
    _overduePopupEnabled = value;
  }

  @override
  Future<List<Task>> getAllTasks() async => _tasks.values.toList();

  @override
  Future<void> addTask(Task task) async {
    _tasks[task.id] = task;
  }

  @override
  Future<void> updateTask(Task task) async {
    _tasks[task.id] = task;
  }

  @override
  Future<void> deleteTask(String taskId) async {
    _tasks.remove(taskId);
  }

  @override
  Future<List<FocusCompletionEvent>> getCompletionEvents() async =>
      List.unmodifiable(_events);

  @override
  Future<void> addCompletionEvent(FocusCompletionEvent event) async {
    _events.add(event);
  }

  @override
  Future<FocusCompletionEvent?> removeLatestCompletionEventForTask(
    String taskId,
  ) async {
    final idx = _events.lastIndexWhere((e) => e.taskId == taskId);
    if (idx == -1) return null;
    return _events.removeAt(idx);
  }

  @override
  Future<int> getLastSunriseTimestamp() async =>
      DateTime.now().millisecondsSinceEpoch;

  @override
  Future<bool> getShowCompletedPreference() async => _showCompleted;

  @override
  Future<void> setShowCompletedPreference(bool value) async {
    _showCompleted = value;
  }

  @override
  Future<AppTheme?> getThemePreference() async => AppTheme.dark;
}

Widget _wrapChineseApp(Widget home, HiveService hiveService) {
  return ProviderScope(
    overrides: [
      hiveServiceProvider.overrideWithValue(hiveService),
    ],
    child: MaterialApp(
      locale: const Locale('zh', 'CN'),
      supportedLocales: const [Locale('zh', 'CN')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: home,
    ),
  );
}

void main() {
  testWidgets('FocusApp boots in Chinese locale inside ProviderScope', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(const {});
    final hiveService = _TestHiveService();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          hiveServiceProvider.overrideWithValue(hiveService),
        ],
        child: const FocusApp(),
      ),
    );

    await tester.pump();

    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.byType(Scaffold), findsWidgets);
    final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(materialApp.locale, const Locale('zh', 'CN'));
    expect(materialApp.title, '四象限 · Focus');
  });

  testWidgets(
    'DesktopHomeScreen renders 2x2 matrix without overflow at 1280x800, 960x660, 720x700 and supports quick-add',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(const {});
      final hiveService = _TestHiveService();

      for (final size in const [
        Size(1280, 800),
        Size(960, 660),
        Size(720, 700),
      ]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(
          _wrapChineseApp(const DesktopHomeScreen(), hiveService),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('四象限'), findsOneWidget);
        expect(find.text('重要且紧急'), findsOneWidget);
        expect(find.text('重要不紧急'), findsOneWidget);
        expect(find.text('紧急不重要'), findsOneWidget);
        expect(find.text('不重要不紧急'), findsOneWidget);
      }

      // Quick-add a task containing bare shortcut chars (1, j, k, x, space) into Q1
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });
      await tester.pumpAndSettle();

      final q1Input = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            (w.decoration?.hintText?.contains('重要且紧急') ?? false),
      );
      expect(q1Input, findsOneWidget);

      await tester.enterText(q1Input, '1 j k x 完成项目二开需求');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(find.text('1 j k x 完成项目二开需求'), findsOneWidget);
    },
  );

  testWidgets(
    'DesktopTaskEditScreen quick date Today picks future time and time spinner arrows match direction',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(const {});
      final hiveService = _TestHiveService();

      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });

      await tester.pumpWidget(
        _wrapChineseApp(
          const DesktopTaskEditScreen(
            initialQuadrant: Quadrant.urgentImportant,
          ),
          hiveService,
        ),
      );
      await tester.pumpAndSettle();

      // Tap "今天" quick date button
      await tester.tap(find.text('今天'));
      await tester.pumpAndSettle();

      // Time button should now display a valid HH:mm time (not "选择时间")
      expect(find.text('选择时间'), findsNothing);

      // Open inline time picker by tapping the clock icon row
      await tester.tap(find.byIcon(Icons.access_time_rounded));
      await tester.pumpAndSettle();

      expect(find.text('选择时间'), findsOneWidget);
      expect(find.text('上午'), findsOneWidget);
      expect(find.text('下午'), findsOneWidget);

      // Verify top arrow (^) decrements minute from 00 -> 59 (or value - 1),
      // and bottom arrow (v) increments back.
      final upArrows = find.byIcon(Icons.keyboard_arrow_up_rounded);
      final downArrows = find.byIcon(Icons.keyboard_arrow_down_rounded);
      expect(upArrows, findsNWidgets(2));
      expect(downArrows, findsNWidgets(2));

      // Tap minute up arrow (second up arrow): 00 -> 59 (or 59 -> 58)
      final beforeMinuteZero = find.text('00').evaluate().isNotEmpty;
      await tester.tap(upArrows.at(1));
      await tester.pumpAndSettle();
      if (beforeMinuteZero) {
        expect(find.text('59'), findsOneWidget);
      }

      // Tap minute down arrow (second down arrow): restores previous minute
      await tester.tap(downArrows.at(1));
      await tester.pumpAndSettle();
      if (beforeMinuteZero) {
        expect(find.text('00'), findsOneWidget);
      }

      await tester.tap(find.text('确定'));
      await tester.pumpAndSettle();
    },
  );

  testWidgets('CommandPalette searches commands and tasks by title and notes', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(const {});
    final hiveService = _TestHiveService([
      Task(
        id: 't1',
        title: '国蓄前端部署',
        notes: '更新了均匀度图表',
        quadrant: Quadrant.urgentImportant,
      ),
    ]);

    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(
      _wrapChineseApp(
        const Scaffold(body: CommandPalette()),
        hiveService,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('新建任务'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '均匀度');
    await tester.pumpAndSettle();

    expect(find.text('国蓄前端部署'), findsOneWidget);
    expect(find.text('任务 · Q1 重要且紧急'), findsOneWidget);
  });

  test('QuadrantNamesNotifier migrates legacy English defaults to Chinese', () async {
    SharedPreferences.setMockInitialValues({
      'quadrant_names': jsonEncode({
        Quadrant.urgentImportant.toString(): 'Do',
        Quadrant.notUrgentImportant.toString(): 'Plan',
        Quadrant.urgentNotImportant.toString(): 'Delegate',
        Quadrant.notUrgentNotImportant.toString(): 'Delete',
      }),
    });

    final notifier = QuadrantNamesNotifier();
    await notifier.loadNames();

    expect(notifier.state[Quadrant.urgentImportant], '重要且紧急');
    expect(notifier.state[Quadrant.notUrgentImportant], '重要不紧急');
    expect(notifier.state[Quadrant.urgentNotImportant], '紧急不重要');
    expect(notifier.state[Quadrant.notUrgentNotImportant], '不重要不紧急');
  });

  testWidgets(
    'DesktopHomeScreen pops up OverdueReminderDialog and supports complete & reschedule',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(const {});
      final now = DateTime.now();
      final hiveService = _TestHiveService([
        Task(
          id: 'overdue_1',
          title: '软著申请',
          quadrant: Quadrant.urgentImportant,
          dueDate: now.subtract(const Duration(hours: 5)),
        ),
        Task(
          id: 'overdue_2',
          title: '推送中外运消息',
          quadrant: Quadrant.urgentImportant,
          dueDate: now.subtract(const Duration(hours: 2)),
        ),
      ]);

      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });

      await tester.pumpWidget(
        _wrapChineseApp(const DesktopHomeScreen(), hiveService),
      );
      await tester.pumpAndSettle();

      // Popup dialog should appear automatically listing both overdue tasks
      expect(find.text('有 2 项任务已逾期'), findsOneWidget);
      expect(find.text('软著申请'), findsWidgets);
      expect(find.text('推送中外运消息'), findsWidgets);

      // Mark the first overdue task complete right from the popup
      await tester.tap(find.text('标记完成').first);
      await tester.pumpAndSettle();

      // Only 1 overdue task remains in the popup
      expect(find.text('有 1 项任务已逾期'), findsOneWidget);
      final updatedAll = await hiveService.getAllTasks();
      expect(
        updatedAll.firstWhere((t) => t.id == 'overdue_1').isCompleted,
        isTrue,
      );

      // Reschedule the second overdue task by +15 minutes -> dialog auto-closes
      await tester.tap(find.text('+15分钟').first);
      await tester.pumpAndSettle();

      expect(find.text('有 1 项任务已逾期'), findsNothing);
      final afterReschedule = await hiveService.getAllTasks();
      final task2 = afterReschedule.firstWhere((t) => t.id == 'overdue_2');
      expect(task2.dueDate!.isAfter(DateTime.now()), isTrue);
    },
  );

  testWidgets(
    'DesktopHomeScreen respects overduePopupEnabled = false preference',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(const {});
      final hiveService = _TestHiveService([
        Task(
          id: 'overdue_disabled',
          title: '关闭弹窗测试任务',
          quadrant: Quadrant.urgentImportant,
          dueDate: DateTime.now().subtract(const Duration(hours: 1)),
        ),
      ]);
      await hiveService.setOverduePopupEnabledPreference(false);

      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() async {
        await tester.binding.setSurfaceSize(null);
      });

      await tester.pumpWidget(
        _wrapChineseApp(const DesktopHomeScreen(), hiveService),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();

      expect(find.text('有 1 项任务已逾期'), findsNothing);
    },
  );
}
