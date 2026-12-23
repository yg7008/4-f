import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/quadrant_enum.dart';
import '../models/task_models.dart';

class OverdueReminderDialog extends StatefulWidget {
  final List<Task> initialTasks;
  final Future<void> Function(Task task) onCompleteTask;
  final Future<void> Function(Task task, DateTime nextDueDate) onRescheduleTask;
  final void Function(Task task) onOpenTask;
  final VoidCallback onSnoozeAll;

  const OverdueReminderDialog({
    super.key,
    required this.initialTasks,
    required this.onCompleteTask,
    required this.onRescheduleTask,
    required this.onOpenTask,
    required this.onSnoozeAll,
  });

  @override
  State<OverdueReminderDialog> createState() => _OverdueReminderDialogState();
}

class _OverdueReminderDialogState extends State<OverdueReminderDialog> {
  late List<Task> _tasks;
  final Set<String> _busyTaskIds = <String>{};

  @override
  void initState() {
    super.initState();
    _tasks = List<Task>.from(widget.initialTasks);
  }

  Color _quadrantColor(Quadrant q) {
    switch (q) {
      case Quadrant.urgentImportant:
        return const Color(0xFFEF4444);
      case Quadrant.notUrgentImportant:
        return const Color(0xFF10B981);
      case Quadrant.urgentNotImportant:
        return const Color(0xFFF59E0B);
      case Quadrant.notUrgentNotImportant:
        return const Color(0xFF6B7280);
    }
  }

  String _quadrantCode(Quadrant q) {
    switch (q) {
      case Quadrant.urgentImportant:
        return 'Q1';
      case Quadrant.notUrgentImportant:
        return 'Q2';
      case Quadrant.urgentNotImportant:
        return 'Q3';
      case Quadrant.notUrgentNotImportant:
        return 'Q4';
    }
  }

  String _formatOverdueDuration(DateTime dueDate) {
    final now = DateTime.now();
    final diff = now.difference(dueDate);
    if (diff.inMinutes < 1) {
      return '刚刚到期';
    }
    if (diff.inMinutes < 60) {
      return '已逾期 ${diff.inMinutes} 分钟';
    }
    if (diff.inHours < 24) {
      final mins = diff.inMinutes % 60;
      return mins > 0
          ? '已逾期 ${diff.inHours} 小时 $mins 分钟'
          : '已逾期 ${diff.inHours} 小时';
    }
    final days = diff.inDays;
    final hours = diff.inHours % 24;
    return hours > 0 ? '已逾期 $days 天 $hours 小时' : '已逾期 $days 天';
  }

  String _formatDueTimestamp(DateTime dueDate) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dueDay = DateTime(dueDate.year, dueDate.month, dueDate.day);
    final timeStr = DateFormat('HH:mm').format(dueDate);
    final dayDiff = today.difference(dueDay).inDays;
    if (dayDiff == 0) return '今天 $timeStr';
    if (dayDiff == 1) return '昨天 $timeStr';
    if (dayDiff == 2) return '前天 $timeStr';
    return DateFormat('M月d日 HH:mm').format(dueDate);
  }

  Future<void> _handleComplete(Task task) async {
    if (_busyTaskIds.contains(task.id)) return;
    setState(() => _busyTaskIds.add(task.id));
    HapticFeedback.lightImpact();
    try {
      await widget.onCompleteTask(task);
      if (!mounted) return;
      setState(() {
        _tasks.removeWhere((t) => t.id == task.id);
        _busyTaskIds.remove(task.id);
      });
      if (_tasks.isEmpty && mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) {
        setState(() => _busyTaskIds.remove(task.id));
      }
    }
  }

  Future<void> _handleReschedule(Task task, DateTime nextDueDate) async {
    if (_busyTaskIds.contains(task.id)) return;
    setState(() => _busyTaskIds.add(task.id));
    HapticFeedback.selectionClick();
    try {
      await widget.onRescheduleTask(task, nextDueDate);
      if (!mounted) return;
      setState(() {
        _tasks.removeWhere((t) => t.id == task.id);
        _busyTaskIds.remove(task.id);
      });
      if (_tasks.isEmpty && mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) {
        setState(() => _busyTaskIds.remove(task.id));
      }
    }
  }

  DateTime _tomorrowAtSameTime(DateTime? previousDue) {
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day).add(
      const Duration(days: 1),
    );
    final hour = previousDue != null &&
            (previousDue.hour != 0 || previousDue.minute != 0)
        ? previousDue.hour
        : 9;
    final minute = previousDue?.minute ?? 0;
    return DateTime(tomorrow.year, tomorrow.month, tomorrow.day, hour, minute);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = cs.brightness == Brightness.dark;
    const danger = Color(0xFFEF4444);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540, maxHeight: 580),
        child: Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1F1C26) : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: danger.withValues(alpha: isDark ? 0.45 : 0.30),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.18),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.fromLTRB(20, 18, 16, 16),
                decoration: BoxDecoration(
                  color: danger.withValues(alpha: isDark ? 0.14 : 0.07),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(19),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: danger.withValues(alpha: isDark ? 0.25 : 0.14),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(
                        Icons.notifications_active_rounded,
                        color: danger,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _tasks.length == 1
                                ? '有 1 项任务已逾期'
                                : '有 ${_tasks.length} 项任务已逾期',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: cs.onSurface,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '请及时处理，或直接推迟到新的提醒时间',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: cs.onSurface.withValues(alpha: 0.65),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: '稍后提醒',
                      onPressed: () {
                        widget.onSnoozeAll();
                        Navigator.of(context).pop();
                      },
                      icon: Icon(
                        Icons.close_rounded,
                        color: cs.onSurface.withValues(alpha: 0.6),
                        size: 20,
                      ),
                    ),
                  ],
                ),
              ),

              // Task list
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  itemCount: _tasks.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final task = _tasks[index];
                    final qColor = _quadrantColor(task.quadrant);
                    final isBusy = _busyTaskIds.contains(task.id);
                    final due = task.dueDate;

                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.04)
                            : const Color(0xFFFFF8F8),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: danger.withValues(alpha: isDark ? 0.25 : 0.18),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: qColor.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  _quadrantCode(task.quadrant),
                                  style: TextStyle(
                                    color: qColor,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  task.title,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: cs.onSurface,
                                    fontSize: 14.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (due != null) ...[
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                const Icon(
                                  Icons.warning_amber_rounded,
                                  size: 14,
                                  color: danger,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${_formatOverdueDuration(due)} · 原定 ${_formatDueTimestamp(due)}',
                                  style: const TextStyle(
                                    color: danger,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              _ActionChipButton(
                                label: '标记完成',
                                icon: Icons.check_circle_outline_rounded,
                                color: const Color(0xFF10B981),
                                filled: true,
                                enabled: !isBusy,
                                onTap: () => _handleComplete(task),
                              ),
                              _ActionChipButton(
                                label: '+15分钟',
                                icon: Icons.snooze_rounded,
                                color: cs.primary,
                                enabled: !isBusy,
                                onTap: () => _handleReschedule(
                                  task,
                                  DateTime.now().add(
                                    const Duration(minutes: 15),
                                  ),
                                ),
                              ),
                              _ActionChipButton(
                                label: '+1小时',
                                icon: Icons.schedule_rounded,
                                color: cs.primary,
                                enabled: !isBusy,
                                onTap: () => _handleReschedule(
                                  task,
                                  DateTime.now().add(const Duration(hours: 1)),
                                ),
                              ),
                              _ActionChipButton(
                                label: '改到明天',
                                icon: Icons.wb_sunny_outlined,
                                color: const Color(0xFFF59E0B),
                                enabled: !isBusy,
                                onTap: () => _handleReschedule(
                                  task,
                                  _tomorrowAtSameTime(task.dueDate),
                                ),
                              ),
                              _ActionChipButton(
                                label: '查看详情',
                                icon: Icons.open_in_new_rounded,
                                color: cs.onSurface.withValues(alpha: 0.72),
                                enabled: !isBusy,
                                onTap: () {
                                  Navigator.of(context).pop();
                                  widget.onOpenTask(task);
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),

              // Footer
              Container(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: cs.outlineVariant.withValues(alpha: 0.4),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 14,
                      color: cs.onSurface.withValues(alpha: 0.5),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '若未处理，30 分钟后会再次桌面提醒',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: cs.onSurface.withValues(alpha: 0.55),
                          fontSize: 12,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        widget.onSnoozeAll();
                        Navigator.of(context).pop();
                      },
                      child: const Text('30分钟后再提醒'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionChipButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool filled;
  final bool enabled;
  final VoidCallback onTap;

  const _ActionChipButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
    this.filled = false,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).colorScheme.brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: filled
                ? color.withValues(alpha: isDark ? 0.25 : 0.14)
                : color.withValues(alpha: isDark ? 0.12 : 0.08),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: color.withValues(alpha: filled ? 0.45 : 0.22),
              width: 0.8,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13.5, color: color),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
