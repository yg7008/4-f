import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';

import '../models/quadrant_enum.dart';
import '../models/task_models.dart';
import '../providers/filter_provider.dart';
import '../providers/overdue_popup_provider.dart';
import '../providers/quadrant_names_provider.dart';
import '../providers/show_completed_provider.dart';
import '../providers/task_provider.dart';
import '../providers/windows_update_provider.dart';
import '../services/desktop_event_bus.dart';
import '../services/notification_service.dart';
import '../utils/quick_task_parser.dart';
import '../widgets/app_dialog.dart';
import '../widgets/command_palatte.dart';
import '../widgets/desktop_secondary_views.dart';
import '../widgets/desktop_settings_flyout.dart';
import '../widgets/desktop_task_drawer.dart';
import '../widgets/overdue_reminder_dialog.dart';
import '../widgets/task_image_attachments.dart';
import '../widgets/draggle_area.dart';
import '../widgets/quadrant_edit_dialog.dart';
import '../widgets/window_controls.dart';
import '../widgets/windows_update_dialog.dart';

class OpenCommandPaletteIntent extends Intent {
  const OpenCommandPaletteIntent();
}

class ToggleFocusModeIntent extends Intent {
  const ToggleFocusModeIntent();
}

class AddTaskIntent extends Intent {
  const AddTaskIntent();
}

class ToggleShowCompletedIntent extends Intent {
  const ToggleShowCompletedIntent();
}

class OpenSettingsIntent extends Intent {
  const OpenSettingsIntent();
}

class OpenShortcutHelpIntent extends Intent {
  const OpenShortcutHelpIntent();
}

const Color _q1 = Color(0xFFFF4757);
const Color _q2 = Color(0xFF2ED573);

bool _isDarkScheme(ColorScheme cs) => cs.brightness == Brightness.dark;

Color _surfaceTone(ColorScheme cs, {double dark = 0.78, double light = 0.94}) {
  return cs.surface.withValues(alpha: _isDarkScheme(cs) ? dark : light);
}

Color _surfaceInk(
  ColorScheme cs, {
  double dark = 0.55,
  double light = 0.72,
}) {
  return cs.onSurface.withValues(alpha: _isDarkScheme(cs) ? dark : light);
}

BoxDecoration _glassBox(
  ColorScheme cs, {
  double radius = 14,
  double borderOpacity = 0.10,
  Color? borderColor,
  double borderWidth = 0.6,
}) {
  return BoxDecoration(
    color: _surfaceTone(cs),
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(
      color: borderColor ??
          _surfaceInk(
            cs,
            dark: borderOpacity,
            light: borderOpacity + 0.06,
          ),
      width: borderWidth,
    ),
  );
}

ui.ImageFilter _blurFilter() => ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20);

class _PillButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback onTap;
  final Color? color;
  final bool filled;

  const _PillButton({
    required this.label,
    required this.onTap,
    this.icon,
    this.color,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    final cs = Theme.of(context).colorScheme;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          decoration: BoxDecoration(
            color: filled
                ? c.withValues(alpha: 0.16)
                : _surfaceInk(cs, dark: 0.06, light: 0.08),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: filled
                  ? c.withValues(alpha: 0.38)
                  : _surfaceInk(cs, dark: 0.10, light: 0.16),
              width: 0.6,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 16,
                  color: filled ? c : _surfaceInk(cs, dark: 0.65, light: 0.78),
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: filled ? c : _surfaceInk(cs, dark: 0.75, light: 0.82),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FloatingBackButton extends StatelessWidget {
  final VoidCallback onTap;
  const _FloatingBackButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: _surfaceInk(cs, dark: 0.07, light: 0.08),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: _surfaceInk(cs, dark: 0.10, light: 0.16),
              width: 0.6,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.chevron_left_rounded,
                size: 18,
                color: _surfaceInk(cs, dark: 0.7, light: 0.8),
              ),
              const SizedBox(width: 3),
              Text(
                '返回四象限',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: _surfaceInk(cs, dark: 0.7, light: 0.8),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterChips extends ConsumerWidget {
  const _FilterChips();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(filterProvider);
    final cs = Theme.of(context).colorScheme;
    final filters = [
      TaskViewFilter.All,
      TaskViewFilter.Daily,
      TaskViewFilter.Weekly,
    ];
    final labels = ['全部', '今天', '本周'];

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: _surfaceInk(cs, dark: 0.05, light: 0.07),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: _surfaceInk(cs, dark: 0.08, light: 0.14),
          width: 0.6,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(filters.length, (i) {
          final selected = filter == filters[i];
          return MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: () {
                ref.read(filterProvider.notifier).state = filters[i];
                HapticFeedback.selectionClick();
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: selected
                      ? _surfaceInk(cs, dark: 0.12, light: 0.14)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: selected
                        ? _surfaceInk(cs, dark: 0.14, light: 0.18)
                        : Colors.transparent,
                    width: 0.6,
                  ),
                ),
                child: Text(
                  labels[i],
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected
                        ? _surfaceInk(cs, dark: 0.94, light: 0.92)
                        : _surfaceInk(cs, dark: 0.50, light: 0.65),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _SearchPill extends StatelessWidget {
  final VoidCallback onTap;
  const _SearchPill({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 230,
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(
            color: _surfaceInk(cs, dark: 0.06, light: 0.07),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: _surfaceInk(cs, dark: 0.10, light: 0.15),
              width: 0.6,
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.search_rounded,
                size: 16,
                color: _surfaceInk(cs, dark: 0.45, light: 0.55),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  '搜索任务或命令…',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: _surfaceInk(cs, dark: 0.45, light: 0.55),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: _surfaceInk(cs, dark: 0.06, light: 0.08),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: _surfaceInk(cs, dark: 0.08, light: 0.14),
                    width: 0.5,
                  ),
                ),
                child: Text(
                  'Ctrl+K',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: _surfaceInk(cs, dark: 0.45, light: 0.58),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsPill extends StatelessWidget {
  final GlobalKey settingsKey;
  final VoidCallback? onToggleFocusMode;
  final VoidCallback? onOpenShortcuts;

  const _SettingsPill({
    required this.settingsKey,
    this.onToggleFocusMode,
    this.onOpenShortcuts,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Tooltip(
      message: '设置 (Ctrl+,)',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          key: settingsKey,
          onTap: () => showDesktopSettingsFlyout(
            context,
            settingsKey,
            onToggleFocusMode: onToggleFocusMode,
            onOpenShortcuts: onOpenShortcuts,
          ),
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: _surfaceInk(cs, dark: 0.06, light: 0.08),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: _surfaceInk(cs, dark: 0.10, light: 0.16),
                width: 0.6,
              ),
            ),
            child: Icon(
              Icons.settings_outlined,
              size: 17,
              color: _surfaceInk(cs, dark: 0.65, light: 0.78),
            ),
          ),
        ),
      ),
    );
  }
}

class _DesktopTaskCard extends StatefulWidget {
  final Task task;
  final String quadrantLabel;
  final bool selected;
  final VoidCallback onSelect;
  final VoidCallback onOpen;
  final VoidCallback onToggleComplete;
  final VoidCallback onDelete;
  final ValueChanged<Quadrant> onMoveToQuadrant;
  final Map<Quadrant, String> quadrantNames;

  const _DesktopTaskCard({
    super.key,
    required this.task,
    required this.quadrantLabel,
    required this.selected,
    required this.onSelect,
    required this.onOpen,
    required this.onToggleComplete,
    required this.onDelete,
    required this.onMoveToQuadrant,
    required this.quadrantNames,
  });

  @override
  State<_DesktopTaskCard> createState() => _DesktopTaskCardState();
}

class _DesktopTaskCardState extends State<_DesktopTaskCard> {
  bool _hovered = false;

  String _formatChineseDueDate(DateTime due, bool isOverdue, bool isDueSoon) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dueDay = DateTime(due.year, due.month, due.day);
    final diffDays = dueDay.difference(today).inDays;
    final hasTime = due.hour != 0 || due.minute != 0;
    final timeStr = hasTime
        ? ' ${due.hour.toString().padLeft(2, '0')}:${due.minute.toString().padLeft(2, '0')}'
        : '';

    String dateLabel;
    if (diffDays == 0) {
      dateLabel = '今天$timeStr';
    } else if (diffDays == 1) {
      dateLabel = '明天$timeStr';
    } else if (diffDays == -1) {
      dateLabel = '昨天$timeStr';
    } else if (due.year == now.year) {
      dateLabel = '${due.month}月${due.day}日$timeStr';
    } else {
      dateLabel = '${due.year}年${due.month}月${due.day}日$timeStr';
    }

    if (isOverdue) return '已逾期 · $dateLabel';
    if (isDueSoon) return '即将到期 · $dateLabel';
    return dateLabel;
  }

  Future<void> _showContextMenu(BuildContext context, Offset globalPos) async {
    final cs = Theme.of(context).colorScheme;
    final task = widget.task;
    final choice = await showMenu<String>(
      context: context,
      color: cs.surface,
      position: RelativeRect.fromLTRB(
        globalPos.dx,
        globalPos.dy,
        globalPos.dx,
        globalPos.dy,
      ),
      items: [
        const PopupMenuItem(
          value: 'edit',
          child: Row(
            children: [
              Icon(Icons.edit_outlined, size: 16),
              SizedBox(width: 8),
              Text('编辑任务'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'toggle',
          child: Row(
            children: [
              Icon(
                task.isCompleted
                    ? Icons.undo_rounded
                    : Icons.check_circle_outline_rounded,
                size: 16,
                color: _q2,
              ),
              const SizedBox(width: 8),
              Text(task.isCompleted ? '恢复为待办' : '标记已完成'),
            ],
          ),
        ),
        const PopupMenuDivider(),
        ...Quadrant.values
            .where((q) => q != task.quadrant)
            .map(
              (q) => PopupMenuItem(
                value: 'move:${q.index}',
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: q.color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '移至 ${q.shortTag} · ${widget.quadrantNames[q] ?? q.title}',
                    ),
                  ],
                ),
              ),
            ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: 'delete',
          child: Row(
            children: [
              Icon(Icons.delete_outline_rounded, size: 16, color: cs.error),
              const SizedBox(width: 8),
              Text('删除任务', style: TextStyle(color: cs.error)),
            ],
          ),
        ),
      ],
    );
    if (choice == null) return;
    if (choice == 'edit') {
      widget.onOpen();
    } else if (choice == 'toggle') {
      widget.onToggleComplete();
    } else if (choice == 'delete') {
      widget.onDelete();
    } else if (choice.startsWith('move:')) {
      final idx = int.tryParse(choice.substring(5));
      if (idx != null && idx >= 0 && idx < Quadrant.values.length) {
        widget.onMoveToQuadrant(Quadrant.values[idx]);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = _isDarkScheme(cs);
    final task = widget.task;
    final qColor = task.quadrant.color;
    final now = DateTime.now();
    final isOverdue =
        task.dueDate != null && task.dueDate!.isBefore(now) && !task.isCompleted;
    final isDueSoon = task.dueDate != null &&
        !task.isCompleted &&
        !isOverdue &&
        task.dueDate!.difference(now).inMinutes <= 60;

    final cardContent = MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onSelect,
        onDoubleTap: widget.onOpen,
        onSecondaryTapDown: (details) =>
            _showContextMenu(context, details.globalPosition),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          decoration: BoxDecoration(
            color: widget.selected
                ? qColor.withValues(alpha: isDark ? 0.11 : 0.05)
                : _hovered
                    ? _surfaceInk(cs, dark: 0.07, light: 0.045)
                    : _surfaceInk(cs, dark: 0.035, light: 0.025),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: widget.selected
                  ? qColor.withValues(alpha: isDark ? 0.45 : 0.35)
                  : isOverdue
                      ? _q1.withValues(alpha: 0.32)
                      : _hovered
                          ? _surfaceInk(cs, dark: 0.14, light: 0.14)
                          : _surfaceInk(cs, dark: 0.07, light: 0.09),
              width: widget.selected ? 1.0 : 0.7,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(9.5),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    width: widget.selected ? 3.5 : 0,
                    color: qColor,
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 10,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: widget.onToggleComplete,
                              child: Padding(
                                padding:
                                    const EdgeInsets.only(top: 1, right: 10),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 140),
                                  width: 20,
                                  height: 20,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: task.isCompleted
                                        ? qColor
                                        : Colors.transparent,
                                    border: Border.all(
                                      color: task.isCompleted
                                          ? qColor
                                          : isOverdue
                                              ? _q1
                                              : _surfaceInk(
                                                  cs,
                                                  dark: 0.38,
                                                  light: 0.35,
                                                ),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: task.isCompleted
                                      ? const Icon(
                                          Icons.check_rounded,
                                          size: 14,
                                          color: Colors.white,
                                        )
                                      : null,
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  task.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 15,
                                    height: 1.35,
                                    fontWeight: task.isCompleted
                                        ? FontWeight.w400
                                        : FontWeight.w600,
                                    color: task.isCompleted
                                        ? _surfaceInk(
                                            cs,
                                            dark: 0.42,
                                            light: 0.45,
                                          )
                                        : isOverdue
                                            ? _q1
                                            : cs.onSurface,
                                    decoration: task.isCompleted
                                        ? TextDecoration.lineThrough
                                        : TextDecoration.none,
                                    decorationColor: _surfaceInk(
                                      cs,
                                      dark: 0.42,
                                      light: 0.45,
                                    ),
                                  ),
                                ),
                                if (task.notes != null &&
                                    task.notes!.trim().isNotEmpty &&
                                    task.notes!.trim() !=
                                        task.title.trim()) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    task.notes!.trim(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      color: _surfaceInk(
                                        cs,
                                        dark: 0.50,
                                        light: 0.56,
                                      ),
                                    ),
                                  ),
                                ],
                                if (task.imagePaths.isNotEmpty ||
                                    task.attachmentPaths.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  TaskImagePreviewStrip(
                                    imagePaths: task.imagePaths,
                                    attachmentPaths: task.attachmentPaths,
                                    thumbSize: 38,
                                    maxVisible: 3,
                                  ),
                                ],
                                if (task.dueDate != null) ...[
                                  const SizedBox(height: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isOverdue
                                          ? _q1.withValues(alpha: 0.12)
                                          : isDueSoon
                                              ? const Color(0xFFFFA726)
                                                  .withValues(alpha: 0.14)
                                              : _surfaceInk(
                                                  cs,
                                                  dark: 0.07,
                                                  light: 0.06,
                                                ),
                                      borderRadius: BorderRadius.circular(5),
                                      border: Border.all(
                                        color: isOverdue
                                            ? _q1.withValues(alpha: 0.35)
                                            : _surfaceInk(
                                                cs,
                                                dark: 0.10,
                                                light: 0.12,
                                              ),
                                        width: 0.5,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          isOverdue
                                              ? Icons.warning_amber_rounded
                                              : isDueSoon
                                                  ? Icons.timer_outlined
                                                  : Icons.schedule_rounded,
                                          size: 13,
                                          color: isOverdue
                                              ? _q1
                                              : isDueSoon
                                                  ? const Color(0xFFFFA726)
                                                  : _surfaceInk(
                                                      cs,
                                                      dark: 0.58,
                                                      light: 0.62,
                                                    ),
                                        ),
                                        const SizedBox(width: 5),
                                        Flexible(
                                          child: Text(
                                            _formatChineseDueDate(
                                              task.dueDate!,
                                              isOverdue,
                                              isDueSoon,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w500,
                                              color: isOverdue
                                                  ? _q1
                                                  : isDueSoon
                                                      ? const Color(0xFFFFA726)
                                                      : _surfaceInk(
                                                          cs,
                                                          dark: 0.65,
                                                          light: 0.68,
                                                        ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          AnimatedOpacity(
                            duration: const Duration(milliseconds: 120),
                            opacity: _hovered || widget.selected ? 1.0 : 0.0,
                            child: IgnorePointer(
                              ignoring: !(_hovered || widget.selected),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Tooltip(
                                    message: '编辑详情',
                                    child: InkWell(
                                      onTap: widget.onOpen,
                                      borderRadius: BorderRadius.circular(6),
                                      child: Padding(
                                        padding: const EdgeInsets.all(5),
                                        child: Icon(
                                          Icons.edit_outlined,
                                          size: 16,
                                          color: _surfaceInk(
                                            cs,
                                            dark: 0.65,
                                            light: 0.65,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Tooltip(
                                    message: '更多操作（或右键）',
                                    child: Builder(
                                      builder: (btnCtx) => InkWell(
                                        onTap: () {
                                          final box = btnCtx.findRenderObject()
                                              as RenderBox?;
                                          if (box == null) return;
                                          final pos = box.localToGlobal(
                                            Offset(0, box.size.height),
                                          );
                                          _showContextMenu(context, pos);
                                        },
                                        borderRadius: BorderRadius.circular(6),
                                        child: Padding(
                                          padding: const EdgeInsets.all(5),
                                          child: Icon(
                                            Icons.more_horiz_rounded,
                                            size: 17,
                                            color: _surfaceInk(
                                              cs,
                                              dark: 0.60,
                                              light: 0.60,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return Draggable<Task>(
      data: task,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: Material(
        color: Colors.transparent,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 280),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: qColor.withValues(alpha: 0.6), width: 1.2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.25),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: qColor, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  task.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: cs.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.35, child: cardContent),
      child: cardContent,
    );
  }
}

enum _DesktopViewMode { matrix, schedule, review }

class DesktopHomeScreen extends ConsumerStatefulWidget {
  const DesktopHomeScreen({super.key});

  @override
  ConsumerState<DesktopHomeScreen> createState() => _DesktopHomeScreenState();
}

class _DesktopHomeScreenState extends ConsumerState<DesktopHomeScreen>
    with TickerProviderStateMixin {
  late final AnimationController _fadeCtrl;
  late final Animation<double> _fadeAnim;
  StreamSubscription<DesktopShellEvent>? _desktopShellSub;
  ProviderSubscription<List<Task>>? _taskReminderSub;
  Timer? _dueReminderTimer;
  Timer? _updateCheckTimer;
  final FocusNode _homeFocusNode = FocusNode();
  final ScrollController _focusTaskListController = ScrollController();
  final Map<String, DateTime> _taskSnoozedUntil = <String, DateTime>{};
  final Map<String, DateTime> _taskLastToastAt = <String, DateTime>{};
  bool _isOverdueDialogOpen = false;
  static const Duration _overdueRepeatInterval = Duration(minutes: 30);
  final Map<String, GlobalKey> _taskRowKeys = <String, GlobalKey>{};

  late final Map<Quadrant, TextEditingController> _quickAddControllers;
  late final Map<Quadrant, FocusNode> _quickAddFocusNodes;
  late final Map<Quadrant, ScrollController> _quadrantScrollControllers;

  Quadrant _selectedQuadrant = Quadrant.urgentImportant;
  Quadrant? _hoveredQuadrant;
  String? _selectedTaskId;
  bool _isFocusMode = false;
  _DesktopViewMode _viewMode = _DesktopViewMode.matrix;
  bool _drawerOpen = false;
  Task? _drawerTask;
  Quadrant _drawerInitialQuadrant = Quadrant.urgentImportant;

  final GlobalKey _settingsKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _quickAddControllers = {
      for (final q in Quadrant.values) q: TextEditingController(),
    };
    _quickAddFocusNodes = {
      for (final q in Quadrant.values) q: FocusNode(),
    };
    _quadrantScrollControllers = {
      for (final q in Quadrant.values) q: ScrollController(),
    };

    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);
    _fadeCtrl.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _homeFocusNode.requestFocus();
    });

    _desktopShellSub = DesktopEventBus.instance.stream.listen((event) async {
      if (!mounted) return;
      switch (event.type) {
        case DesktopShellEventType.showWindow:
          if (await windowManager.isMinimized()) {
            await windowManager.restore();
          }
          await windowManager.show();
          await windowManager.focus();
          break;
        case DesktopShellEventType.openCommandPalette:
          _openCommandPalette();
          break;
        case DesktopShellEventType.quickAddTask:
          if (await windowManager.isMinimized()) {
            await windowManager.restore();
          }
          await windowManager.show();
          await windowManager.focus();
          if (!mounted) break;
          _navigateToAddTask(context);
          break;
      }
    });

    final notificationService = NotificationService();
    notificationService.initialize();
    notificationService.onNotificationResponse = _handleNotificationResponse;
    _taskReminderSub = ref.listenManual<List<Task>>(taskProvider, (
      previous,
      next,
    ) {
      _pruneReminderTracking(next);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_checkOverdueReminders());
        }
      });
    }, fireImmediately: true);
    _dueReminderTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => unawaited(_checkOverdueReminders()),
    );
    if (!kIsWeb && Platform.isWindows) {
      _updateCheckTimer = Timer(const Duration(seconds: 4), () {
        if (mounted) {
          unawaited(
            ref
                .read(windowsUpdateProvider.notifier)
                .checkForUpdates(silent: true),
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _desktopShellSub?.cancel();
    _taskReminderSub?.close();
    _dueReminderTimer?.cancel();
    _updateCheckTimer?.cancel();
    NotificationService().onNotificationResponse = null;
    _homeFocusNode.dispose();
    _focusTaskListController.dispose();
    for (final c in _quickAddControllers.values) {
      c.dispose();
    }
    for (final f in _quickAddFocusNodes.values) {
      f.dispose();
    }
    for (final s in _quadrantScrollControllers.values) {
      s.dispose();
    }
    _fadeCtrl.dispose();
    super.dispose();
  }

  GlobalKey _taskRowKey(String taskId) {
    return _taskRowKeys.putIfAbsent(taskId, GlobalKey.new);
  }

  List<Task> _tasksInQuadrant(List<Task> filteredTasks, Quadrant q) {
    final list = filteredTasks.where((t) => t.quadrant == q).toList();
    list.sort((a, b) {
      if (a.isCompleted != b.isCompleted) {
        return a.isCompleted ? 1 : -1;
      }
      if (!a.isCompleted) {
        if (a.dueDate != null && b.dueDate != null) {
          final cmp = a.dueDate!.compareTo(b.dueDate!);
          if (cmp != 0) return cmp;
        } else if (a.dueDate != null) {
          return -1;
        } else if (b.dueDate != null) {
          return 1;
        }
      }
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return list;
  }

  List<Task> _currentScopedTasks() {
    final tasks = ref.read(taskProvider);
    final filter = ref.read(filterProvider);
    final showCompleted = ref.read(showCompletedTasksProvider).value ?? false;
    final filtered = _filtered(tasks, filter, showCompleted);
    return _tasksInQuadrant(filtered, _selectedQuadrant)
        .where((t) => !t.isCompleted)
        .toList();
  }

  void _syncSelectedTask([List<Task>? scoped]) {
    final visible = scoped ?? _currentScopedTasks();
    final selectedExists = _selectedTaskId != null &&
        visible.any((task) => task.id == _selectedTaskId);

    if (visible.isEmpty) {
      if (_selectedTaskId != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            setState(() => _selectedTaskId = null);
          }
        });
      }
      return;
    }

    if (!selectedExists) {
      final nextId = visible.first.id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() => _selectedTaskId = nextId);
          _ensureSelectedTaskVisible();
        }
      });
    }
  }

  Task? _selectedTask([List<Task>? scoped]) {
    final visible = scoped ?? _currentScopedTasks();
    if (visible.isEmpty) return null;
    return visible.where((task) => task.id == _selectedTaskId).firstOrNull ??
        visible.first;
  }

  void _selectTaskByOffset(int offset) {
    final visible = _currentScopedTasks();
    if (visible.isEmpty) return;

    final currentIndex = _selectedTaskId == null
        ? 0
        : visible.indexWhere((task) => task.id == _selectedTaskId);
    final safeIndex = currentIndex < 0 ? 0 : currentIndex;
    final nextIndex = (safeIndex + offset).clamp(0, visible.length - 1);
    final nextId = visible[nextIndex].id;

    if (nextId == _selectedTaskId) return;

    setState(() => _selectedTaskId = nextId);
    _ensureSelectedTaskVisible();
    HapticFeedback.selectionClick();
  }

  void _ensureSelectedTaskVisible() {
    final taskId = _selectedTaskId;
    if (taskId == null) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final itemContext = _taskRowKeys[taskId]?.currentContext;
      if (itemContext == null || !mounted) return;
      Scrollable.ensureVisible(
        itemContext,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  void _openTask(Task task) {
    setState(() {
      _selectedQuadrant = task.quadrant;
      _selectedTaskId = task.id;
      _drawerTask = task;
      _drawerInitialQuadrant = task.quadrant;
      _drawerOpen = true;
    });
  }

  void _closeDrawer() {
    if (!_drawerOpen) return;
    setState(() {
      _drawerOpen = false;
      _drawerTask = null;
    });
    if (mounted) _homeFocusNode.requestFocus();
  }

  void _openSelectedTask() {
    final task = _selectedTask();
    if (task == null) return;
    _openTask(task);
  }

  Future<void> _toggleTaskCompletion(Task task) async {
    final willComplete = !task.isCompleted;
    await ref.read(taskProvider.notifier).setTaskCompletion(
          task.id,
          willComplete,
        );
    HapticFeedback.lightImpact();
    if (willComplete && mounted) {
      _showCompletionSnackbar(context, task);
    }
  }

  void _toggleSelectedTaskCompletion() {
    final task = _selectedTask();
    if (task == null) return;
    _toggleTaskCompletion(task);
  }

  void _deleteTaskWithUndo(Task task) {
    ref.read(taskProvider.notifier).removeFromState(task.id);
    HapticFeedback.mediumImpact();

    final bottomPadding = !kIsWeb && Platform.isWindows ? 40.0 : 0.0;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    final controller = messenger.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.delete_outline_rounded, color: Colors.white, size: 16),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '已删除「${task.title}」',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 14),
              ),
            ),
          ],
        ),
        backgroundColor: Colors.red.shade600,
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottomPadding),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 4),
        action: SnackBarAction(
          label: '撤销',
          textColor: Colors.white,
          onPressed: () {
            ref.read(taskProvider.notifier).restoreTask(task);
            HapticFeedback.selectionClick();
          },
        ),
      ),
    );

    controller.closed.then((reason) {
      if (reason != SnackBarClosedReason.action) {
        ref.read(taskProvider.notifier).commitDelete(task.id);
      }
    });
  }

  void _deleteSelectedTask() {
    final task = _selectedTask();
    if (task == null) return;
    _deleteTaskWithUndo(task);
  }

  void _moveTaskToQuadrant(Task task, Quadrant quadrant) {
    if (task.quadrant == quadrant) return;
    ref.read(taskProvider.notifier).moveTaskToQuadrant(task.id, quadrant);
    setState(() {
      _selectedQuadrant = quadrant;
      _selectedTaskId = task.id;
    });
    HapticFeedback.mediumImpact();
  }

  void _moveSelectedTaskToQuadrant(Quadrant quadrant) {
    final task = _selectedTask();
    if (task == null || task.quadrant == quadrant) return;
    _moveTaskToQuadrant(task, quadrant);
  }

  Future<void> _submitQuickAdd(Quadrant quadrant) async {
    final controller = _quickAddControllers[quadrant]!;
    final raw = controller.text.trim();
    if (raw.isEmpty) return;

    final parsed = QuickTaskParser.parse(raw);
    await ref.read(taskProvider.notifier).addTask(
          title: parsed.title,
          quadrant: quadrant,
          dueDate: parsed.dueDate,
        );
    controller.clear();
    if (mounted) {
      setState(() => _selectedQuadrant = quadrant);
      _quickAddFocusNodes[quadrant]?.requestFocus();
    }
    HapticFeedback.lightImpact();
  }

  Future<void> _renameQuadrant(Quadrant quadrant, String currentName) async {
    await showAppDialog(
      context: context,
      builder: (_) => QuadrantEditDialog(
        quadrant: quadrant,
        currentName: currentName,
      ),
    );
    if (mounted) _homeFocusNode.requestFocus();
  }

  void _openCommandPalette() {
    showDialog(
      context: context,
      builder: (_) => CommandPalette(
        onToggleFocusMode: _toggleFocusMode,
        onToggleShowCompleted: () =>
            ref.read(showCompletedTasksProvider.notifier).toggle(),
        onOpenSettings: () => showDesktopSettingsFlyout(
          context,
          _settingsKey,
          onToggleFocusMode: _toggleFocusMode,
          onOpenShortcuts: _showShortcutsHelp,
        ),
        onOpenShortcuts: _showShortcutsHelp,
        onOpenSelectedTask: _openSelectedTask,
        onCompleteSelectedTask: _toggleSelectedTaskCompletion,
        onDeleteSelectedTask: _deleteSelectedTask,
      ),
    ).then((_) {
      if (mounted) _homeFocusNode.requestFocus();
    });
  }

  Future<void> _bringWindowToFront({bool flashTopMost = false}) async {
    if (kIsWeb || !(Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      return;
    }
    try {
      if (await windowManager.isMinimized()) {
        await windowManager.restore();
      }
      await windowManager.show();
      if (flashTopMost && Platform.isWindows) {
        await windowManager.setAlwaysOnTop(true);
      }
      await windowManager.focus();
      if (flashTopMost && Platform.isWindows) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
        await windowManager.setAlwaysOnTop(false);
      }
    } catch (_) {
      // Ignore in test environments where window_manager native channel is absent.
    }
  }

  void _pruneReminderTracking(List<Task> tasks) {
    final now = DateTime.now();
    final activeOverdueIds = tasks
        .where((t) => !t.isCompleted && t.dueDate != null && !t.dueDate!.isAfter(now))
        .map((t) => t.id)
        .toSet();
    _taskSnoozedUntil.removeWhere((id, _) => !activeOverdueIds.contains(id));
    _taskLastToastAt.removeWhere((id, _) => !activeOverdueIds.contains(id));
  }

  String _formatOverdueShortHint(DateTime dueDate) {
    final diff = DateTime.now().difference(dueDate);
    if (diff.inMinutes < 1) return '刚刚到期';
    if (diff.inMinutes < 60) return '已逾期 ${diff.inMinutes} 分钟';
    if (diff.inHours < 24) return '已逾期 ${diff.inHours} 小时';
    return '已逾期 ${diff.inDays} 天';
  }

  Future<void> _handleNotificationResponse(NotificationResponse response) async {
    if (!mounted) return;
    String? taskId = response.payload;
    String action = response.actionId ?? '';

    if (action.contains('::')) {
      final parts = action.split('::');
      action = parts.first;
      if (parts.length > 1 && parts[1].isNotEmpty) {
        taskId = parts[1];
      }
    }

    if (action == 'open_overdue') {
      await _bringWindowToFront(flashTopMost: true);
      if (mounted) {
        await _checkOverdueReminders(forcePopup: true);
      }
      return;
    }

    if (taskId == null || taskId.isEmpty) {
      await _bringWindowToFront();
      return;
    }

    final tasks = ref.read(taskProvider);
    final task = tasks.where((t) => t.id == taskId).firstOrNull;
    if (task == null) {
      await _bringWindowToFront();
      return;
    }

    if (action == 'mark_done') {
      if (!task.isCompleted) {
        await ref.read(taskProvider.notifier).setTaskCompletion(task.id, true);
      }
      return;
    }

    if (action == 'snooze_15') {
      final nextDue = DateTime.now().add(const Duration(minutes: 15));
      _taskSnoozedUntil.remove(task.id);
      _taskLastToastAt.remove(task.id);
      await ref
          .read(taskProvider.notifier)
          .updateTask(task.copyWith(dueDate: nextDue));
      return;
    }

    // Default click on toast body or 'open_task' button: bring window up & open drawer.
    await _bringWindowToFront();
    if (!mounted) return;
    _openTask(task);
  }

  Future<void> _checkOverdueReminders({bool forcePopup = false}) async {
    if (!mounted) return;
    final tasks = ref.read(taskProvider);
    if (tasks.isEmpty) return;

    final now = DateTime.now();
    final overdueTasks = tasks
        .where(
          (t) =>
              !t.isCompleted && t.dueDate != null && !t.dueDate!.isAfter(now),
        )
        .toList()
      ..sort((a, b) {
        final qCmp = a.quadrant.index.compareTo(b.quadrant.index);
        if (qCmp != 0) return qCmp;
        return a.dueDate!.compareTo(b.dueDate!);
      });

    if (overdueTasks.isEmpty) return;

    final pendingTasks = forcePopup
        ? overdueTasks
        : overdueTasks.where((t) {
            final snoozedUntil = _taskSnoozedUntil[t.id];
            return snoozedUntil == null || !snoozedUntil.isAfter(now);
          }).toList();

    if (pendingTasks.isEmpty) return;

    // 1. Fire Windows / desktop native toast notification.
    final tasksToToast = forcePopup
        ? pendingTasks
        : pendingTasks.where((t) {
            final lastSent = _taskLastToastAt[t.id];
            return lastSent == null ||
                now.difference(lastSent) >= _overdueRepeatInterval;
          }).toList();

    if (tasksToToast.isNotEmpty) {
      for (final task in tasksToToast) {
        _taskLastToastAt[task.id] = now;
      }
      unawaited(_sendOverdueDesktopToast(tasksToToast));
    }

    // 2. Show strong desktop popup dialog if enabled.
    bool popupEnabled = true;
    try {
      popupEnabled = await ref.read(overduePopupProvider.future);
    } catch (_) {
      popupEnabled = ref.read(overduePopupProvider).value ?? true;
    }
    if (!forcePopup && !popupEnabled) return;
    if (_isOverdueDialogOpen || !mounted) return;

    _isOverdueDialogOpen = true;
    unawaited(_bringWindowToFront(flashTopMost: true));
    if (!mounted) {
      _isOverdueDialogOpen = false;
      return;
    }

    final batchIds = pendingTasks.map((t) => t.id).toList();
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: true,
        barrierColor: Colors.black54,
        builder: (dialogContext) => OverdueReminderDialog(
          initialTasks: pendingTasks,
          onCompleteTask: (task) async {
            _taskSnoozedUntil.remove(task.id);
            _taskLastToastAt.remove(task.id);
            await ref
                .read(taskProvider.notifier)
                .setTaskCompletion(task.id, true);
          },
          onRescheduleTask: (task, nextDueDate) async {
            _taskSnoozedUntil.remove(task.id);
            _taskLastToastAt.remove(task.id);
            await ref
                .read(taskProvider.notifier)
                .updateTask(task.copyWith(dueDate: nextDueDate));
          },
          onOpenTask: (task) {
            _snoozeTaskIds(batchIds);
            if (mounted) {
              _openTask(task);
            }
          },
          onSnoozeAll: () => _snoozeTaskIds(batchIds),
        ),
      );
    } finally {
      _snoozeTaskIds(batchIds);
      _isOverdueDialogOpen = false;
    }
  }

  void _snoozeTaskIds(Iterable<String> taskIds) {
    final until = DateTime.now().add(_overdueRepeatInterval);
    final currentTasks = ref.read(taskProvider);
    final now = DateTime.now();
    for (final id in taskIds) {
      final task = currentTasks.where((t) => t.id == id).firstOrNull;
      if (task != null &&
          !task.isCompleted &&
          task.dueDate != null &&
          !task.dueDate!.isAfter(now)) {
        _taskSnoozedUntil[id] = until;
      }
    }
  }

  Future<void> _sendOverdueDesktopToast(List<Task> tasks) async {
    try {
      final service = NotificationService();
      if (!service.isSupported) return;
      if (tasks.length == 1) {
        final task = tasks.first;
        await service.showNow(
          id: service.notificationIdForTask(task.id),
          title: '任务已逾期 · 请及时处理',
          body: '「${task.title}」',
          subtitle: task.dueDate != null
              ? _formatOverdueShortHint(task.dueDate!)
              : null,
          payload: task.id,
          urgent: true,
          includeTaskActions: true,
        );
      } else {
        final preview = tasks.take(3).map((t) => '• ${t.title}').join('\n');
        final extra = tasks.length > 3 ? '\n等共 ${tasks.length} 项任务' : '';
        await service.showNow(
          id: 900001,
          title: '有 ${tasks.length} 项任务已逾期',
          body: '$preview$extra',
          subtitle: '点击立即查看并处理',
          payload: tasks.first.id,
          urgent: true,
          includeTaskActions: false,
        );
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Desktop overdue toast failed: $e');
      }
    }
  }

  bool _isEditingText() {
    if (_quickAddFocusNodes.values.any((fn) => fn.hasFocus)) return true;
    final primary = FocusManager.instance.primaryFocus;
    final ctx = primary?.context;
    if (ctx == null) return false;
    if (ctx.widget is EditableText) return true;
    return ctx.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  Map<ShortcutActivator, Intent> get _shortcuts => {
        const SingleActivator(LogicalKeyboardKey.keyK, control: true):
            const OpenCommandPaletteIntent(),
        const CharacterActivator('k', control: true):
            const OpenCommandPaletteIntent(),
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true):
            const OpenCommandPaletteIntent(),
        const SingleActivator(LogicalKeyboardKey.keyF, control: true):
            const ToggleFocusModeIntent(),
        const CharacterActivator('f', control: true):
            const ToggleFocusModeIntent(),
        const SingleActivator(LogicalKeyboardKey.keyF, meta: true):
            const ToggleFocusModeIntent(),
        const SingleActivator(LogicalKeyboardKey.keyN, control: true):
            const AddTaskIntent(),
        const CharacterActivator('n', control: true):
            const AddTaskIntent(),
        const SingleActivator(LogicalKeyboardKey.keyN, meta: true):
            const AddTaskIntent(),
        const SingleActivator(LogicalKeyboardKey.keyH, control: true):
            const ToggleShowCompletedIntent(),
        const CharacterActivator('h', control: true):
            const ToggleShowCompletedIntent(),
        const SingleActivator(LogicalKeyboardKey.keyH, meta: true):
            const ToggleShowCompletedIntent(),
        const SingleActivator(LogicalKeyboardKey.comma, control: true):
            const OpenSettingsIntent(),
        const CharacterActivator(',', control: true):
            const OpenSettingsIntent(),
        const SingleActivator(LogicalKeyboardKey.comma, meta: true):
            const OpenSettingsIntent(),
        const SingleActivator(LogicalKeyboardKey.slash, control: true):
            const OpenShortcutHelpIntent(),
        const CharacterActivator('/', control: true):
            const OpenShortcutHelpIntent(),
        const SingleActivator(LogicalKeyboardKey.slash, meta: true):
            const OpenShortcutHelpIntent(),
        const SingleActivator(LogicalKeyboardKey.f1):
            const OpenShortcutHelpIntent(),
      };

  KeyEventResult _handleHomeKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    final isCtrlOrMeta = HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;
    final isAlt = HardwareKeyboard.instance.isAltPressed;

    if (isCtrlOrMeta) {
      switch (event.logicalKey) {
        case LogicalKeyboardKey.keyK:
          _openCommandPalette();
          return KeyEventResult.handled;
        case LogicalKeyboardKey.keyN:
          _navigateToAddTask(context);
          return KeyEventResult.handled;
        case LogicalKeyboardKey.keyF:
          _toggleFocusMode();
          return KeyEventResult.handled;
        case LogicalKeyboardKey.keyH:
          ref.read(showCompletedTasksProvider.notifier).toggle();
          return KeyEventResult.handled;
        case LogicalKeyboardKey.comma:
          showDesktopSettingsFlyout(
            context,
            _settingsKey,
            onToggleFocusMode: _toggleFocusMode,
            onOpenShortcuts: _showShortcutsHelp,
          );
          return KeyEventResult.handled;
        case LogicalKeyboardKey.slash:
          _showShortcutsHelp();
          return KeyEventResult.handled;
        default:
          return KeyEventResult.ignored;
      }
    }

    // Never intercept typing inside quick-add or other text inputs.
    if (_isEditingText()) {
      return KeyEventResult.ignored;
    }

    if (isAlt) {
      switch (event.logicalKey) {
        case LogicalKeyboardKey.digit1:
          _moveSelectedTaskToQuadrant(Quadrant.urgentImportant);
          return KeyEventResult.handled;
        case LogicalKeyboardKey.digit2:
          _moveSelectedTaskToQuadrant(Quadrant.notUrgentImportant);
          return KeyEventResult.handled;
        case LogicalKeyboardKey.digit3:
          _moveSelectedTaskToQuadrant(Quadrant.urgentNotImportant);
          return KeyEventResult.handled;
        case LogicalKeyboardKey.digit4:
          _moveSelectedTaskToQuadrant(Quadrant.notUrgentNotImportant);
          return KeyEventResult.handled;
        default:
          return KeyEventResult.ignored;
      }
    }

    switch (event.logicalKey) {
      case LogicalKeyboardKey.escape:
        if (_drawerOpen) {
          _closeDrawer();
          return KeyEventResult.handled;
        }
        if (_isFocusMode) {
          _toggleFocusMode();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      case LogicalKeyboardKey.digit1:
        _selectQuadrant(Quadrant.urgentImportant);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.digit2:
        _selectQuadrant(Quadrant.notUrgentImportant);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.digit3:
        _selectQuadrant(Quadrant.urgentNotImportant);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.digit4:
        _selectQuadrant(Quadrant.notUrgentNotImportant);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowDown:
      case LogicalKeyboardKey.keyJ:
        _selectTaskByOffset(1);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowUp:
      case LogicalKeyboardKey.keyK:
        _selectTaskByOffset(-1);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.enter:
        _openSelectedTask();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.space:
      case LogicalKeyboardKey.keyX:
        _toggleSelectedTaskCompletion();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.delete:
      case LogicalKeyboardKey.backspace:
        _deleteSelectedTask();
        return KeyEventResult.handled;
      default:
        return KeyEventResult.ignored;
    }
  }

  void _selectQuadrant(Quadrant q) {
    setState(() => _selectedQuadrant = q);
    _syncSelectedTask();
    HapticFeedback.selectionClick();
  }

  Map<Type, Action<Intent>> _actions(BuildContext ctx) => {
        OpenCommandPaletteIntent: CallbackAction<OpenCommandPaletteIntent>(
          onInvoke: (_) => _openCommandPalette(),
        ),
        ToggleFocusModeIntent: CallbackAction<ToggleFocusModeIntent>(
          onInvoke: (_) => _toggleFocusMode(),
        ),
        AddTaskIntent: CallbackAction<AddTaskIntent>(
          onInvoke: (_) => _navigateToAddTask(ctx),
        ),
        ToggleShowCompletedIntent: CallbackAction<ToggleShowCompletedIntent>(
          onInvoke: (_) =>
              ref.read(showCompletedTasksProvider.notifier).toggle(),
        ),
        OpenSettingsIntent: CallbackAction<OpenSettingsIntent>(
          onInvoke: (_) => showDesktopSettingsFlyout(
            context,
            _settingsKey,
            onToggleFocusMode: _toggleFocusMode,
            onOpenShortcuts: _showShortcutsHelp,
          ),
        ),
        OpenShortcutHelpIntent: CallbackAction<OpenShortcutHelpIntent>(
          onInvoke: (_) {
            _showShortcutsHelp();
            return null;
          },
        ),
      };

  void _toggleFocusMode() {
    setState(() => _isFocusMode = !_isFocusMode);
    HapticFeedback.mediumImpact();
  }

  void _navigateToAddTask(BuildContext ctx, {Quadrant? initialQuadrant}) {
    setState(() {
      _drawerTask = null;
      _drawerInitialQuadrant = initialQuadrant ?? _selectedQuadrant;
      _drawerOpen = true;
    });
  }

  Future<void> _showShortcutsHelp() async {
    await showAppDialog(
      context: context,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        final globalShortcuts = <(String, String)>[
          ('打开命令面板', 'Ctrl + K'),
          ('新建任务', 'Ctrl + N'),
          ('切换专注模式', 'Ctrl + F'),
          ('显示 / 隐藏已完成任务', 'Ctrl + H'),
          ('打开设置', 'Ctrl + ,'),
          ('查看快捷键说明', 'Ctrl + / 或 F1'),
          ('选择第 1–4 象限', '1, 2, 3, 4'),
          ('上 / 下切换任务', 'J / K 或 ↑ / ↓'),
          ('打开当前选中任务', 'Enter'),
          ('完成当前选中任务', 'Space 或 X'),
          ('删除当前选中任务', 'Delete 或 Backspace'),
          ('移动选中任务到指定象限', 'Alt + 1, 2, 3, 4'),
        ];
        final editorShortcuts = <(String, String)>[
          ('保存任务', 'Ctrl + Enter'),
          ('取消编辑', 'Esc'),
          ('展开 / 收起象限面板', 'Ctrl + Q'),
          ('切换快捷日期', 'Ctrl + D'),
          ('设置所属象限', 'Ctrl + 1, 2, 3, 4'),
          ('设置快捷日期', 'Ctrl + Shift + 1, 2, 3'),
          ('显示编辑器快捷键', '?'),
          ('切换输入框焦点', 'Tab'),
        ];
        final paletteShortcuts = <(String, String)>[
          ('上 / 下移动结果', '↑ / ↓'),
          ('执行高亮命令或打开任务', 'Enter'),
          ('关闭命令面板', 'Esc'),
        ];

        return AppDialogContainer(
          child: SizedBox(
            width: 460,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '快捷键说明',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: cs.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 420),
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _shortcutSectionTitle('主界面', cs),
                        const SizedBox(height: 4),
                        ...globalShortcuts.map((s) => _shortcutRow(s, cs)),
                        const SizedBox(height: 12),
                        _shortcutSectionTitle('任务编辑', cs),
                        const SizedBox(height: 4),
                        ...editorShortcuts.map((s) => _shortcutRow(s, cs)),
                        const SizedBox(height: 12),
                        _shortcutSectionTitle('命令面板', cs),
                        const SizedBox(height: 4),
                        ...paletteShortcuts.map((s) => _shortcutRow(s, cs)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: AppDialogButton(
                    label: '关闭',
                    onTap: () => Navigator.pop(ctx),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (mounted) _homeFocusNode.requestFocus();
  }

  Widget _shortcutSectionTitle(String title, ColorScheme cs) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: cs.onSurface.withValues(alpha: 0.58),
      ),
    );
  }

  Widget _shortcutRow((String, String) s, ColorScheme cs) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              s.$1,
              style: TextStyle(
                fontSize: 14,
                color: cs.onSurface.withValues(alpha: 0.84),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: cs.onSurface.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: cs.onSurface.withValues(alpha: 0.14),
                width: 0.5,
              ),
            ),
            child: Text(
              s.$2,
              style: TextStyle(
                fontSize: 12.5,
                color: cs.onSurface.withValues(alpha: 0.92),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Task> _filtered(List<Task> tasks, TaskViewFilter f, bool showCompleted) {
    final now = DateTime.now();
    Iterable<Task> result =
        showCompleted ? tasks : tasks.where((t) => !t.isCompleted);

    switch (f) {
      case TaskViewFilter.Daily:
        result = result.where(
          (t) => t.dueDate != null && t.dueDate!.isSameDay(now),
        );
        break;
      case TaskViewFilter.Weekly:
        result = result.where(
          (t) =>
              t.dueDate != null &&
              t.dueDate!.isAfter(now.subtract(const Duration(days: 1))) &&
              t.dueDate!.isBefore(now.add(const Duration(days: 7))),
        );
        break;
      case TaskViewFilter.Monthly:
        result = result.where(
          (t) =>
              t.dueDate != null &&
              t.dueDate!.year == now.year &&
              t.dueDate!.month == now.month,
        );
        break;
      case TaskViewFilter.All:
        break;
    }
    return result.toList();
  }

  double _productivityScore(List<Task> tasks) {
    if (tasks.isEmpty) return 0;
    final done = tasks.where((t) => t.isCompleted).length;
    final onTime = tasks
        .where(
          (t) =>
              t.isCompleted &&
              t.dueDate != null &&
              t.updatedAt.isBefore(t.dueDate!),
        )
        .length;
    return ((done / tasks.length) * 0.6 +
            (done > 0 ? onTime / done : 0.0) * 0.4) *
        100;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tasks = ref.watch(taskProvider);
    final filter = ref.watch(filterProvider);
    final showCompleted = ref.watch(showCompletedTasksProvider).value ?? false;
    final quadrantNames = ref.watch(quadrantNamesProvider);

    final filteredTasks = _filtered(tasks, filter, showCompleted);
    _syncSelectedTask(
      _tasksInQuadrant(filteredTasks, _selectedQuadrant)
          .where((t) => !t.isCompleted)
          .toList(),
    );

    final now = DateTime.now();
    final pendingCnt = filteredTasks.where((t) => !t.isCompleted).length;
    final doneCnt = tasks
        .where((t) => t.isCompleted && t.updatedAt.isSameDay(now))
        .length;
    final overdueCnt = filteredTasks
        .where(
          (t) =>
              !t.isCompleted &&
              t.dueDate != null &&
              t.dueDate!.isBefore(now),
        )
        .length;
    final score = _productivityScore(tasks);

    return Focus(
      focusNode: _homeFocusNode,
      autofocus: true,
      onKeyEvent: _handleHomeKeyEvent,
      child: FocusableActionDetector(
        shortcuts: _shortcuts,
        actions: _actions(context),
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () => _homeFocusNode.requestFocus(),
          child: Scaffold(
            backgroundColor: Theme.of(context).scaffoldBackgroundColor,
            body: FadeTransition(
              opacity: _fadeAnim,
              child: Column(
                children: [
                  _buildMenuBar(cs),
                  if (!_isFocusMode && _viewMode != _DesktopViewMode.review)
                    _buildSummaryStrip(
                      cs: cs,
                      pendingCnt: pendingCnt,
                      doneCnt: doneCnt,
                      overdueCnt: overdueCnt,
                      score: score,
                      showCompleted: showCompleted,
                    ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, bodyConstraints) {
                        final mainContent = _isFocusMode
                            ? _buildFocusView(filteredTasks, cs, quadrantNames)
                            : switch (_viewMode) {
                                _DesktopViewMode.matrix => _buildNormalView(
                                    filteredTasks,
                                    cs,
                                    quadrantNames,
                                  ),
                                _DesktopViewMode.schedule =>
                                  DesktopScheduleView(
                                    tasks: filteredTasks,
                                    quadrantNames: quadrantNames,
                                    selectedTaskId: _selectedTaskId,
                                    onSelectTask: (t) => setState(() {
                                      _selectedQuadrant = t.quadrant;
                                      _selectedTaskId = t.id;
                                    }),
                                    onOpenTask: _openTask,
                                    onToggleComplete: _toggleTaskCompletion,
                                    onDeleteTask: _deleteTaskWithUndo,
                                    onMoveTask: _moveTaskToQuadrant,
                                    onAddTask: () =>
                                        _navigateToAddTask(context),
                                  ),
                                _DesktopViewMode.review => DesktopReviewView(
                                    allTasks: tasks,
                                    quadrantNames: quadrantNames,
                                    onOpenTask: _openTask,
                                  ),
                              };

                        final drawer = _drawerOpen
                            ? DesktopTaskDrawer(
                                task: _drawerTask == null
                                    ? null
                                    : tasks
                                            .where(
                                              (t) => t.id == _drawerTask!.id,
                                            )
                                            .firstOrNull ??
                                        _drawerTask,
                                initialQuadrant: _drawerInitialQuadrant,
                                onClose: _closeDrawer,
                                onDelete: _deleteTaskWithUndo,
                              )
                            : null;

                        if (drawer == null) return mainContent;

                        if (bodyConstraints.maxWidth >= 960) {
                          return Row(
                            children: [
                              Expanded(child: mainContent),
                              drawer,
                            ],
                          );
                        }

                        return Stack(
                          children: [
                            Positioned.fill(child: mainContent),
                            Positioned.fill(
                              child: GestureDetector(
                                onTap: _closeDrawer,
                                child: Container(
                                  color: Colors.black.withValues(alpha: 0.25),
                                ),
                              ),
                            ),
                            Positioned(
                              top: 0,
                              bottom: 0,
                              right: 0,
                              child: drawer,
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildViewSwitcher(ColorScheme cs) {
    final items = <(_DesktopViewMode, String, IconData)>[
      (_DesktopViewMode.matrix, '矩阵', Icons.grid_view_rounded),
      (_DesktopViewMode.schedule, '日程', Icons.calendar_today_rounded),
      (_DesktopViewMode.review, '复盘', Icons.insights_rounded),
    ];

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: _surfaceInk(cs, dark: 0.05, light: 0.07),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: _surfaceInk(cs, dark: 0.08, light: 0.14),
          width: 0.6,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: items.map((item) {
          final (mode, label, icon) = item;
          final selected = !_isFocusMode && _viewMode == mode;
          return MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _isFocusMode = false;
                  _viewMode = mode;
                });
                HapticFeedback.selectionClick();
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: selected
                      ? cs.surface
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: selected
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.06),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      icon,
                      size: 14,
                      color: selected
                          ? cs.primary
                          : _surfaceInk(cs, dark: 0.55, light: 0.65),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                        color: selected
                            ? cs.onSurface
                            : _surfaceInk(cs, dark: 0.55, light: 0.68),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildMenuBar(ColorScheme cs) {
    const double barHeight = 52;
    final dividerColor = _surfaceInk(cs, dark: 0.08, light: 0.14);
    return DraggableArea(
      height: barHeight,
      backgroundColor: Colors.transparent,
      child: Container(
        height: barHeight,
        padding: const EdgeInsets.only(left: 14),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: dividerColor, width: 0.6),
          ),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 1000;

            final left = <Widget>[
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: cs.primary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: cs.primary.withValues(alpha: 0.3),
                    width: 0.5,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(7),
                  child: Image.asset(
                    'assets/images/512x512_logo.png',
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Text(
                '四象限',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: cs.onSurface,
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(width: 14),
              _SearchPill(onTap: _openCommandPalette),
            ];

            final right = <Widget>[
              _buildViewSwitcher(cs),
              const SizedBox(width: 8),
              _PillButton(
                label: _isFocusMode ? '退出专注' : '专注模式',
                icon: Icons.center_focus_strong_rounded,
                filled: _isFocusMode,
                color: cs.primary,
                onTap: _toggleFocusMode,
              ),
              const SizedBox(width: 8),
              _PillButton(
                label: '新建任务',
                icon: Icons.add_rounded,
                filled: true,
                color: cs.primary,
                onTap: () => _navigateToAddTask(context),
              ),
              const SizedBox(width: 8),
              Consumer(
                builder: (context, ref, _) {
                  final updateState = ref.watch(windowsUpdateProvider);
                  if (!updateState.shouldShowBadge ||
                      updateState.release == null) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Tooltip(
                      message:
                          '发现新版本 v${updateState.release!.version}，点击一键更新',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () => showWindowsUpdateDialog(context),
                        child: Container(
                          height: 30,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: cs.primary.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: cs.primary.withValues(alpha: 0.35),
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.system_update_alt_rounded,
                                size: 14,
                                color: cs.primary,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                '更新 v${updateState.release!.version}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: cs.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              _SettingsPill(
                settingsKey: _settingsKey,
                onToggleFocusMode: _toggleFocusMode,
                onOpenShortcuts: _showShortcutsHelp,
              ),
              const SizedBox(width: 10),
              Container(
                width: 1,
                height: 20,
                color: dividerColor,
              ),
            ];

            final windowControls = WindowControls(
              colorScheme: cs,
              height: barHeight,
            );

            if (isWide) {
              return Row(
                children: [
                  ...left,
                  const Spacer(),
                  ...right,
                  windowControls,
                ],
              );
            }

            return Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ...left,
                        const SizedBox(width: 16),
                        ...right,
                      ],
                    ),
                  ),
                ),
                windowControls,
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildSummaryStrip({
    required ColorScheme cs,
    required int pendingCnt,
    required int doneCnt,
    required int overdueCnt,
    required double score,
    required bool showCompleted,
  }) {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: _surfaceInk(cs, dark: 0.06, light: 0.10),
            width: 0.5,
          ),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 780;
          final metrics = <Widget>[
            _summaryBadge(cs, '待办', '$pendingCnt', cs.primary),
            const SizedBox(width: 14),
            _summaryBadge(cs, '今日完成', '$doneCnt', _q2),
            const SizedBox(width: 14),
            _summaryBadge(
              cs,
              '已逾期',
              '$overdueCnt',
              overdueCnt > 0 ? _q1 : _surfaceInk(cs, dark: 0.5, light: 0.6),
            ),
            const SizedBox(width: 14),
            _summaryBadge(
              cs,
              '完成率',
              '${score.toStringAsFixed(0)}%',
              _q2,
            ),
          ];

          final controls = <Widget>[
            const _FilterChips(),
            const SizedBox(width: 10),
            MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: () {
                  ref.read(showCompletedTasksProvider.notifier).toggle();
                  HapticFeedback.lightImpact();
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: showCompleted
                        ? cs.primary.withValues(alpha: 0.15)
                        : _surfaceInk(cs, dark: 0.05, light: 0.06),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: showCompleted
                          ? cs.primary.withValues(alpha: 0.35)
                          : _surfaceInk(cs, dark: 0.10, light: 0.14),
                      width: 0.5,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        showCompleted
                            ? Icons.check_box_rounded
                            : Icons.check_box_outline_blank_rounded,
                        size: 15,
                        color: showCompleted
                            ? cs.primary
                            : _surfaceInk(cs, dark: 0.55, light: 0.65),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '显示已完成',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: showCompleted
                              ? cs.primary
                              : _surfaceInk(cs, dark: 0.62, light: 0.72),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Tooltip(
              message: '快捷键说明 (Ctrl+/)',
              child: InkWell(
                onTap: _showShortcutsHelp,
                borderRadius: BorderRadius.circular(999),
                child: Padding(
                  padding: const EdgeInsets.all(5),
                  child: Icon(
                    Icons.help_outline_rounded,
                    size: 17,
                    color: _surfaceInk(cs, dark: 0.52, light: 0.60),
                  ),
                ),
              ),
            ),
          ];

          if (isWide) {
            return Row(
              children: [
                ...metrics,
                const Spacer(),
                ...controls,
              ],
            );
          }

          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ...metrics,
                const SizedBox(width: 16),
                ...controls,
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _summaryBadge(
    ColorScheme cs,
    String label,
    String value,
    Color valueColor,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: _surfaceInk(cs, dark: 0.48, light: 0.60),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: valueColor,
          ),
        ),
      ],
    );
  }

  Widget _buildNormalView(
    List<Task> filteredTasks,
    ColorScheme cs,
    Map<Quadrant, String> quadrantNames,
  ) {
    return Padding(
      padding: const EdgeInsets.all(10),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 760) {
            return SingleChildScrollView(
              child: Column(
                children: [
                  for (final q in Quadrant.values) ...[
                    SizedBox(
                      height: 320,
                      child: _buildQuadrantPane(
                        q,
                        filteredTasks,
                        cs,
                        quadrantNames,
                      ),
                    ),
                    if (q != Quadrant.notUrgentNotImportant)
                      const SizedBox(height: 10),
                  ],
                ],
              ),
            );
          }

          return Column(
            children: [
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _buildQuadrantPane(
                        Quadrant.urgentImportant,
                        filteredTasks,
                        cs,
                        quadrantNames,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildQuadrantPane(
                        Quadrant.notUrgentImportant,
                        filteredTasks,
                        cs,
                        quadrantNames,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _buildQuadrantPane(
                        Quadrant.urgentNotImportant,
                        filteredTasks,
                        cs,
                        quadrantNames,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildQuadrantPane(
                        Quadrant.notUrgentNotImportant,
                        filteredTasks,
                        cs,
                        quadrantNames,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildQuadrantPane(
    Quadrant quadrant,
    List<Task> filteredTasks,
    ColorScheme cs,
    Map<Quadrant, String> quadrantNames,
  ) {
    final qColor = quadrant.color;
    final quadrantName = quadrantNames[quadrant] ?? quadrant.title;
    final scoped = _tasksInQuadrant(filteredTasks, quadrant);
    final now = DateTime.now();
    final pendingInQuad = scoped.where((t) => !t.isCompleted).length;
    final overdueInQuad = scoped
        .where(
          (t) => !t.isCompleted && t.dueDate != null && t.dueDate!.isBefore(now),
        )
        .length;
    final showCompleted = ref.watch(showCompletedTasksProvider).value ?? false;
    final displayCount = showCompleted ? scoped.length : pendingInQuad;
    final isSelectedPane = _selectedQuadrant == quadrant;

    return DragTarget<Task>(
      onWillAcceptWithDetails: (details) => details.data.quadrant != quadrant,
      onAcceptWithDetails: (details) =>
          _moveTaskToQuadrant(details.data, quadrant),
      builder: (context, candidateData, rejectedData) {
        final dropActive = candidateData.isNotEmpty;

        return MouseRegion(
          onEnter: (_) => setState(() => _hoveredQuadrant = quadrant),
          onExit: (_) {
            if (_hoveredQuadrant == quadrant) {
              setState(() => _hoveredQuadrant = null);
            }
          },
          child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () {
            if (_selectedQuadrant != quadrant) {
              _selectQuadrant(quadrant);
            }
          },
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: BackdropFilter(
              filter: _blurFilter(),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                decoration: _glassBox(
                  cs,
                  radius: 14,
                  borderColor: dropActive
                      ? qColor
                      : isSelectedPane
                          ? qColor.withValues(alpha: 0.45)
                          : null,
                  borderWidth: dropActive
                      ? 1.6
                      : isSelectedPane
                          ? 1.0
                          : 0.6,
                ),
                child: Stack(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(height: 3, color: qColor),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 9, 8, 6),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color: qColor.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(5),
                                  border: Border.all(
                                    color: qColor.withValues(alpha: 0.35),
                                    width: 0.5,
                                  ),
                                ),
                                child: Text(
                                  quadrant.shortTag,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: qColor,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Row(
                                  children: [
                                    Flexible(
                                      child: MouseRegion(
                                        cursor: SystemMouseCursors.click,
                                        child: GestureDetector(
                                          onDoubleTap: () => _renameQuadrant(
                                            quadrant,
                                            quadrantName,
                                          ),
                                          child: Text(
                                            quadrantName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w700,
                                              color: cs.onSurface,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 7),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _surfaceInk(
                                          cs,
                                          dark: 0.06,
                                          light: 0.06,
                                        ),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        quadrant.actionHint,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: _surfaceInk(
                                            cs,
                                            dark: 0.55,
                                            light: 0.62,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    AnimatedOpacity(
                                      duration:
                                          const Duration(milliseconds: 120),
                                      opacity: _hoveredQuadrant == quadrant
                                          ? 1.0
                                          : 0.0,
                                      child: IgnorePointer(
                                        ignoring: _hoveredQuadrant != quadrant,
                                        child: Tooltip(
                                          message: '重命名象限',
                                          child: InkWell(
                                            onTap: () => _renameQuadrant(
                                              quadrant,
                                              quadrantName,
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(6),
                                            child: Padding(
                                              padding: const EdgeInsets.all(4),
                                              child: Icon(
                                                Icons.edit_outlined,
                                                size: 15,
                                                color: _surfaceInk(
                                                  cs,
                                                  dark: 0.42,
                                                  light: 0.50,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 4),
                              if (overdueInQuad > 0) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _q1.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: _q1.withValues(alpha: 0.35),
                                      width: 0.5,
                                    ),
                                  ),
                                  child: Text(
                                    '$overdueInQuad 逾期',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: _q1,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 5),
                              ],
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: _surfaceInk(
                                    cs,
                                    dark: 0.06,
                                    light: 0.06,
                                  ),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '$displayCount 项',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: _surfaceInk(
                                      cs,
                                      dark: 0.55,
                                      light: 0.65,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 2),
                              Tooltip(
                                message: '专注此象限',
                                child: IconButton(
                                  onPressed: () {
                                    setState(() {
                                      _selectedQuadrant = quadrant;
                                      _isFocusMode = true;
                                    });
                                    _syncSelectedTask();
                                  },
                                  icon: Icon(
                                    Icons.center_focus_strong_outlined,
                                    size: 18,
                                    color: _surfaceInk(
                                      cs,
                                      dark: 0.55,
                                      light: 0.65,
                                    ),
                                  ),
                                  padding: const EdgeInsets.all(4),
                                  constraints: const BoxConstraints(
                                    minWidth: 30,
                                    minHeight: 30,
                                  ),
                                ),
                              ),
                              Tooltip(
                                message: '添加任务到此象限',
                                child: IconButton(
                                  onPressed: () => _navigateToAddTask(
                                    context,
                                    initialQuadrant: quadrant,
                                  ),
                                  icon: Icon(
                                    Icons.add_rounded,
                                    size: 20,
                                    color: qColor,
                                  ),
                                  padding: const EdgeInsets.all(4),
                                  constraints: const BoxConstraints(
                                    minWidth: 30,
                                    minHeight: 30,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Divider(
                          height: 1,
                          thickness: 0.5,
                          color: _surfaceInk(cs, dark: 0.07, light: 0.09),
                        ),
                        Expanded(
                          child: scoped.isEmpty
                              ? Center(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          '暂无任务',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w500,
                                            color: _surfaceInk(
                                              cs,
                                              dark: 0.35,
                                              light: 0.42,
                                            ),
                                          ),
                                        ),
                                        if (isSelectedPane) ...[
                                          const SizedBox(height: 4),
                                          Text(
                                            '支持直接输入「明天 18:00 任务名」自动识别日期',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              color: _surfaceInk(
                                                cs,
                                                dark: 0.28,
                                                light: 0.36,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                )
                              : ListView.separated(
                                  controller:
                                      _quadrantScrollControllers[quadrant],
                                  padding: const EdgeInsets.fromLTRB(
                                    10,
                                    8,
                                    10,
                                    8,
                                  ),
                                  itemCount: scoped.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(height: 6),
                                  itemBuilder: (ctx, i) {
                                    final task = scoped[i];
                                    return _DesktopTaskCard(
                                      key: _taskRowKey(task.id),
                                      task: task,
                                      quadrantLabel: quadrantName,
                                      quadrantNames: quadrantNames,
                                      selected: task.id == _selectedTaskId,
                                      onSelect: () {
                                        setState(() {
                                          _selectedQuadrant = quadrant;
                                          _selectedTaskId = task.id;
                                        });
                                        _homeFocusNode.requestFocus();
                                      },
                                      onOpen: () => _openTask(task),
                                      onToggleComplete: () =>
                                          _toggleTaskCompletion(task),
                                      onDelete: () =>
                                          _deleteTaskWithUndo(task),
                                      onMoveToQuadrant: (targetQ) =>
                                          _moveTaskToQuadrant(task, targetQ),
                                    );
                                  },
                                ),
                        ),
                        Container(
                          padding: const EdgeInsets.fromLTRB(10, 6, 8, 8),
                          decoration: BoxDecoration(
                            border: Border(
                              top: BorderSide(
                                color: _surfaceInk(
                                  cs,
                                  dark: 0.06,
                                  light: 0.08,
                                ),
                                width: 0.5,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.add_rounded,
                                size: 17,
                                color: qColor.withValues(alpha: 0.8),
                              ),
                              const SizedBox(width: 7),
                              Expanded(
                                child: TextField(
                                  controller: _quickAddControllers[quadrant],
                                  focusNode: _quickAddFocusNodes[quadrant],
                                  textInputAction: TextInputAction.done,
                                  onSubmitted: (_) => _submitQuickAdd(quadrant),
                                  onChanged: (_) => setState(() {}),
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: cs.onSurface,
                                  ),
                                  decoration: InputDecoration(
                                    isDense: true,
                                    contentPadding: const EdgeInsets.symmetric(
                                      vertical: 7,
                                    ),
                                    border: InputBorder.none,
                                    hintText: '快速添加到「$quadrantName」，支持「明天 18:00 …」',
                                    hintStyle: TextStyle(
                                      fontSize: 13.5,
                                      color: _surfaceInk(
                                        cs,
                                        dark: 0.35,
                                        light: 0.45,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Builder(
                                builder: (context) {
                                  final preview = QuickTaskParser.parse(
                                    _quickAddControllers[quadrant]!.text,
                                  ).datePreview;
                                  if (preview == null) {
                                    return const SizedBox.shrink();
                                  }
                                  return Container(
                                    margin: const EdgeInsets.only(right: 6),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: qColor.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      preview,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: qColor,
                                      ),
                                    ),
                                  );
                                },
                              ),
                              Tooltip(
                                message: '快速创建',
                                child: InkWell(
                                  onTap: () => _submitQuickAdd(quadrant),
                                  borderRadius: BorderRadius.circular(6),
                                  child: Padding(
                                    padding: const EdgeInsets.all(4),
                                    child: Icon(
                                      Icons.keyboard_return_rounded,
                                      size: 16,
                                      color: _surfaceInk(
                                        cs,
                                        dark: 0.45,
                                        light: 0.55,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (dropActive)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: Container(
                            decoration: BoxDecoration(
                              color: qColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: cs.surface.withValues(alpha: 0.94),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: qColor.withValues(alpha: 0.65),
                                    width: 1,
                                  ),
                                ),
                                child: Text(
                                  '松开移动到「$quadrantName」',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: qColor,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        );
      },
    );
  }

  Widget _buildFocusView(
    List<Task> tasks,
    ColorScheme cs,
    Map<Quadrant, String> quadrantNames,
  ) {
    final q = _selectedQuadrant;
    final color = q.color;
    final qName = quadrantNames[q] ?? q.title;
    final scoped = _tasksInQuadrant(tasks, q);
    final pendingCount = scoped.where((t) => !t.isCompleted).length;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: BackdropFilter(
              filter: _blurFilter(),
              child: Container(
                decoration: _glassBox(cs, radius: 18),
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Row(
                      children: [
                        _FloatingBackButton(onTap: _toggleFocusMode),
                        const SizedBox(width: 12),
                        Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${q.shortTag} · $qName',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: cs.onSurface,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '剩余 $pendingCount 项',
                          style: TextStyle(
                            fontSize: 13.5,
                            color: _surfaceInk(cs, dark: 0.50, light: 0.65),
                          ),
                        ),
                        const SizedBox(width: 10),
                        _PillButton(
                          label: '新建任务',
                          icon: Icons.add_rounded,
                          filled: true,
                          color: color,
                          onTap: () => _navigateToAddTask(
                            context,
                            initialQuadrant: q,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    FocusPomodoroBar(
                      accent: color,
                      activeTaskTitle: _selectedTask(scoped)?.title,
                    ),
                    const SizedBox(height: 14),
                    Expanded(
                      child: scoped.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.celebration_rounded,
                                    size: 48,
                                    color: color.withValues(alpha: 0.45),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    '全部完成！🎉',
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                      color: cs.onSurface,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : ListView.separated(
                              controller: _focusTaskListController,
                              itemCount: scoped.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 6),
                              itemBuilder: (ctx, i) {
                                final task = scoped[i];
                                return _DesktopTaskCard(
                                  key: _taskRowKey(task.id),
                                  task: task,
                                  quadrantLabel: qName,
                                  quadrantNames: quadrantNames,
                                  selected: task.id == _selectedTaskId,
                                  onSelect: () {
                                    setState(() => _selectedTaskId = task.id);
                                    _homeFocusNode.requestFocus();
                                  },
                                  onOpen: () => _openTask(task),
                                  onToggleComplete: () =>
                                      _toggleTaskCompletion(task),
                                  onDelete: () => _deleteTaskWithUndo(task),
                                  onMoveToQuadrant: (targetQ) =>
                                      _moveTaskToQuadrant(task, targetQ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showCompletionSnackbar(BuildContext ctx, Task task) {
    final bottomPadding = !kIsWeb && Platform.isWindows ? 40.0 : 0.0;
    final messenger = ScaffoldMessenger.of(ctx);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_rounded,
                size: 13,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    '已完成！',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    task.title,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.white.withValues(alpha: 0.88),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        backgroundColor: _q2,
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottomPadding),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        duration: const Duration(seconds: 4),
        action: SnackBarAction(
          label: '撤销',
          textColor: Colors.white,
          onPressed: () {
            ref.read(taskProvider.notifier).setTaskCompletion(task.id, false);
          },
        ),
      ),
    );
  }
}

extension DateTimeExtension on DateTime {
  bool isSameDay(DateTime other) =>
      year == other.year && month == other.month && day == other.day;
}
