import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/quadrant_enum.dart';
import '../models/task_models.dart';

class DesktopScheduleView extends StatelessWidget {
  final List<Task> tasks;
  final Map<Quadrant, String> quadrantNames;
  final String? selectedTaskId;
  final ValueChanged<Task> onSelectTask;
  final ValueChanged<Task> onOpenTask;
  final ValueChanged<Task> onToggleComplete;
  final ValueChanged<Task> onDeleteTask;
  final void Function(Task task, Quadrant target) onMoveTask;
  final VoidCallback onAddTask;

  const DesktopScheduleView({
    super.key,
    required this.tasks,
    required this.quadrantNames,
    required this.selectedTaskId,
    required this.onSelectTask,
    required this.onOpenTask,
    required this.onToggleComplete,
    required this.onDeleteTask,
    required this.onMoveTask,
    required this.onAddTask,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final tomorrowStart = todayStart.add(const Duration(days: 1));
    final dayAfterTomorrow = todayStart.add(const Duration(days: 2));
    final weekEnd = todayStart.add(const Duration(days: 7));

    final overdue = <Task>[];
    final today = <Task>[];
    final tomorrow = <Task>[];
    final thisWeek = <Task>[];
    final later = <Task>[];
    final unscheduled = <Task>[];

    for (final t in tasks) {
      final due = t.dueDate;
      if (due == null) {
        unscheduled.add(t);
      } else if (!t.isCompleted && due.isBefore(now)) {
        overdue.add(t);
      } else if (!due.isBefore(todayStart) && due.isBefore(tomorrowStart)) {
        today.add(t);
      } else if (!due.isBefore(tomorrowStart) &&
          due.isBefore(dayAfterTomorrow)) {
        tomorrow.add(t);
      } else if (!due.isBefore(dayAfterTomorrow) && due.isBefore(weekEnd)) {
        thisWeek.add(t);
      } else if (due.isBefore(todayStart)) {
        overdue.add(t);
      } else {
        later.add(t);
      }
    }

    int byDue(Task a, Task b) {
      if (a.isCompleted != b.isCompleted) return a.isCompleted ? 1 : -1;
      if (a.dueDate != null && b.dueDate != null) {
        return a.dueDate!.compareTo(b.dueDate!);
      }
      return b.updatedAt.compareTo(a.updatedAt);
    }

    overdue.sort(byDue);
    today.sort(byDue);
    tomorrow.sort(byDue);
    thisWeek.sort(byDue);
    later.sort(byDue);
    unscheduled.sort(byDue);

    final sections = <(String, Color, List<Task>)>[
      if (overdue.isNotEmpty) ('已逾期', const Color(0xFFFF4757), overdue),
      ('今天', cs.primary, today),
      ('明天', const Color(0xFF2ED573), tomorrow),
      if (thisWeek.isNotEmpty) ('未来 7 天', const Color(0xFFFFA502), thisWeek),
      if (later.isNotEmpty) ('更晚', cs.onSurface.withValues(alpha: 0.6), later),
      if (unscheduled.isNotEmpty)
        ('未设截止时间', cs.onSurface.withValues(alpha: 0.5), unscheduled),
    ];

    if (tasks.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.event_available_rounded,
              size: 44,
              color: cs.onSurface.withValues(alpha: 0.25),
            ),
            const SizedBox(height: 10),
            Text(
              '当前筛选下暂无日程任务',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: cs.onSurface.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onAddTask,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('新建任务'),
            ),
          ],
        ),
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 880),
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          itemCount: sections.length,
          itemBuilder: (context, idx) {
            final (title, accent, items) = sections[idx];
            return Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: cs.onSurface,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${items.length} 项',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (items.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: cs.surface.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: cs.onSurface.withValues(alpha: 0.08),
                        ),
                      ),
                      child: Text(
                        '暂无安排',
                        style: TextStyle(
                          fontSize: 13.5,
                          color: cs.onSurface.withValues(alpha: 0.45),
                        ),
                      ),
                    )
                  else
                    ...items.map((task) => _buildScheduleRow(context, task)),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildScheduleRow(BuildContext context, Task task) {
    final cs = Theme.of(context).colorScheme;
    final isDark = cs.brightness == Brightness.dark;
    final selected = task.id == selectedTaskId;
    final qColor = task.quadrant.color;
    final qName = quadrantNames[task.quadrant] ?? task.quadrant.title;

    String? timeLabel;
    if (task.dueDate != null) {
      final d = task.dueDate!;
      final hh = d.hour.toString().padLeft(2, '0');
      final mm = d.minute.toString().padLeft(2, '0');
      timeLabel = '${d.month}月${d.day}日 $hh:$mm';
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: GestureDetector(
        onTap: () {
          onSelectTask(task);
          onOpenTask(task);
        },
        onSecondaryTapDown: (details) async {
          final choice = await showMenu<String>(
            context: context,
            position: RelativeRect.fromLTRB(
              details.globalPosition.dx,
              details.globalPosition.dy,
              details.globalPosition.dx,
              details.globalPosition.dy,
            ),
            items: [
              const PopupMenuItem(value: 'edit', child: Text('编辑任务')),
              PopupMenuItem(
                value: 'toggle',
                child: Text(task.isCompleted ? '恢复为待办' : '标记已完成'),
              ),
              const PopupMenuDivider(),
              ...Quadrant.values
                  .where((q) => q != task.quadrant)
                  .map(
                    (q) => PopupMenuItem(
                      value: 'move:${q.index}',
                      child: Text(
                        '移至 ${q.shortTag} · ${quadrantNames[q] ?? q.title}',
                      ),
                    ),
                  ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'delete',
                child: Text('删除任务', style: TextStyle(color: cs.error)),
              ),
            ],
          );
          if (choice == null) return;
          if (choice == 'edit') {
            onOpenTask(task);
          } else if (choice == 'toggle') {
            onToggleComplete(task);
          } else if (choice == 'delete') {
            onDeleteTask(task);
          } else if (choice.startsWith('move:')) {
            final idx = int.tryParse(choice.substring(5));
            if (idx != null && idx >= 0 && idx < Quadrant.values.length) {
              onMoveTask(task, Quadrant.values[idx]);
            }
          }
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: selected
                ? qColor.withValues(alpha: isDark ? 0.14 : 0.08)
                : cs.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected
                  ? qColor.withValues(alpha: 0.5)
                  : cs.onSurface.withValues(alpha: isDark ? 0.09 : 0.10),
            ),
          ),
          child: Row(
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onToggleComplete(task),
                child: Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: task.isCompleted ? qColor : Colors.transparent,
                      border: Border.all(
                        color: task.isCompleted
                            ? qColor
                            : cs.onSurface.withValues(alpha: 0.35),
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
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight:
                            task.isCompleted ? FontWeight.w400 : FontWeight.w600,
                        decoration: task.isCompleted
                            ? TextDecoration.lineThrough
                            : TextDecoration.none,
                        color: task.isCompleted
                            ? cs.onSurface.withValues(alpha: 0.45)
                            : cs.onSurface,
                      ),
                    ),
                    if (task.notes != null && task.notes!.trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        task.notes!.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          color: cs.onSurface.withValues(alpha: 0.55),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: qColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${task.quadrant.shortTag} $qName',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: qColor,
                  ),
                ),
              ),
              if (timeLabel != null) ...[
                const SizedBox(width: 10),
                Text(
                  timeLabel,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: cs.onSurface.withValues(alpha: 0.65),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class DesktopReviewView extends StatelessWidget {
  final List<Task> allTasks;
  final Map<Quadrant, String> quadrantNames;
  final ValueChanged<Task> onOpenTask;

  const DesktopReviewView({
    super.key,
    required this.allTasks,
    required this.quadrantNames,
    required this.onOpenTask,
  });

  String _buildWeeklyMarkdown() {
    final now = DateTime.now();
    final weekAgo = now.subtract(const Duration(days: 7));
    final completedThisWeek = allTasks
        .where((t) => t.isCompleted && !t.updatedAt.isBefore(weekAgo))
        .toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final nextKeyTasks = allTasks
        .where(
          (t) =>
              !t.isCompleted &&
              (t.quadrant == Quadrant.urgentImportant ||
                  t.quadrant == Quadrant.notUrgentImportant),
        )
        .toList();

    final buf = StringBuffer();
    buf.writeln('# 周报复盘（${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}）');
    buf.writeln();
    buf.writeln('## 本周已完成（${completedThisWeek.length} 项）');
    if (completedThisWeek.isEmpty) {
      buf.writeln('- 暂无本周已完成任务');
    } else {
      for (final t in completedThisWeek) {
        final qName = quadrantNames[t.quadrant] ?? t.quadrant.title;
        buf.writeln('- [${t.quadrant.shortTag} $qName] ${t.title}');
      }
    }
    buf.writeln();
    buf.writeln('## 下步重点（Q1/Q2 待办，共 ${nextKeyTasks.length} 项）');
    if (nextKeyTasks.isEmpty) {
      buf.writeln('- 当前无高优先级待办');
    } else {
      for (final t in nextKeyTasks) {
        final qName = quadrantNames[t.quadrant] ?? t.quadrant.title;
        buf.writeln('- [${t.quadrant.shortTag} $qName] ${t.title}');
      }
    }
    return buf.toString();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = cs.brightness == Brightness.dark;
    final now = DateTime.now();
    final weekAgo = now.subtract(const Duration(days: 7));

    final completedAll = allTasks.where((t) => t.isCompleted).toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final completedThisWeek = completedAll
        .where((t) => !t.updatedAt.isBefore(weekAgo))
        .toList();
    final pendingAll = allTasks.where((t) => !t.isCompleted).toList();
    final completionRate = allTasks.isEmpty
        ? 0
        : ((completedAll.length / allTasks.length) * 100).round();

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 920),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '工作复盘与周报',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: cs.onSurface,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '基于本地任务记录自动汇总各象限分布与近期完成情况',
                        style: TextStyle(
                          fontSize: 13,
                          color: cs.onSurface.withValues(alpha: 0.55),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  FilledButton.icon(
                    onPressed: () {
                      final md = _buildWeeklyMarkdown();
                      Clipboard.setData(ClipboardData(text: md));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('已复制 Markdown 周报到剪贴板'),
                          behavior: SnackBarBehavior.floating,
                          duration: Duration(seconds: 2),
                        ),
                      );
                    },
                    icon: const Icon(Icons.copy_rounded, size: 17),
                    label: const Text(
                      '复制本周周报 (Markdown)',
                      style: TextStyle(fontSize: 13.5),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // KPI row
              Row(
                children: [
                  Expanded(
                    child: _kpiCard(
                      cs,
                      isDark,
                      '近 7 天完成',
                      '${completedThisWeek.length}',
                      const Color(0xFF2ED573),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _kpiCard(
                      cs,
                      isDark,
                      '累计已完成',
                      '${completedAll.length}',
                      cs.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _kpiCard(
                      cs,
                      isDark,
                      '当前待办',
                      '${pendingAll.length}',
                      const Color(0xFFFFA502),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _kpiCard(
                      cs,
                      isDark,
                      '总完成率',
                      '$completionRate%',
                      const Color(0xFF2ED573),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              // Quadrant distribution
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cs.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: cs.onSurface.withValues(alpha: isDark ? 0.10 : 0.10),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '四象限精力分布',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ...Quadrant.values.map((q) {
                      final inQ = allTasks.where((t) => t.quadrant == q).length;
                      final doneQ = allTasks
                          .where((t) => t.quadrant == q && t.isCompleted)
                          .length;
                      final ratio =
                          allTasks.isEmpty ? 0.0 : inQ / allTasks.length;
                      final name = quadrantNames[q] ?? q.title;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 155,
                              child: Text(
                                '${q.shortTag} · $name',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: cs.onSurface,
                                ),
                              ),
                            ),
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: LinearProgressIndicator(
                                  value: ratio,
                                  minHeight: 10,
                                  backgroundColor:
                                      cs.onSurface.withValues(alpha: 0.07),
                                  valueColor: AlwaysStoppedAnimation(q.color),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            SizedBox(
                              width: 100,
                              child: Text(
                                '$doneQ/$inQ 已完成',
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: cs.onSurface.withValues(alpha: 0.65),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              // Recent completed tasks
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cs.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: cs.onSurface.withValues(alpha: isDark ? 0.10 : 0.10),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '最近已完成（${completedAll.length} 项）',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (completedAll.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Center(
                          child: Text(
                            '完成任务后，这里会自动沉淀你的成果记录',
                            style: TextStyle(
                              fontSize: 13.5,
                              color: cs.onSurface.withValues(alpha: 0.5),
                            ),
                          ),
                        ),
                      )
                    else
                      ...completedAll.take(15).map((task) {
                        final d = task.updatedAt;
                        final dateStr =
                            '${d.month}月${d.day}日 ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
                        return InkWell(
                          onTap: () => onOpenTask(task),
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 8,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.check_circle_rounded,
                                  size: 17,
                                  color: task.quadrant.color,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    task.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: cs.onSurface,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  dateStr,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: cs.onSurface.withValues(alpha: 0.5),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _kpiCard(
    ColorScheme cs,
    bool isDark,
    String label,
    String value,
    Color accent,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: cs.onSurface.withValues(alpha: isDark ? 0.10 : 0.10),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              color: cs.onSurface.withValues(alpha: 0.58),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}

class FocusPomodoroBar extends StatefulWidget {
  final Color accent;
  final String? activeTaskTitle;

  const FocusPomodoroBar({
    super.key,
    required this.accent,
    this.activeTaskTitle,
  });

  @override
  State<FocusPomodoroBar> createState() => _FocusPomodoroBarState();
}

class _FocusPomodoroBarState extends State<FocusPomodoroBar> {
  int _presetMinutes = 25;
  int _remainingSeconds = 25 * 60;
  bool _running = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _selectPreset(int minutes) {
    _timer?.cancel();
    setState(() {
      _presetMinutes = minutes;
      _remainingSeconds = minutes * 60;
      _running = false;
    });
  }

  void _toggleRun() {
    if (_running) {
      _timer?.cancel();
      setState(() => _running = false);
      return;
    }
    if (_remainingSeconds <= 0) {
      _remainingSeconds = _presetMinutes * 60;
    }
    setState(() => _running = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_remainingSeconds <= 1) {
        _timer?.cancel();
        setState(() {
          _remainingSeconds = 0;
          _running = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('本轮专注计时已完成，休息一下吧！'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else {
        setState(() => _remainingSeconds -= 1);
      }
    });
  }

  void _reset() {
    _timer?.cancel();
    setState(() {
      _running = false;
      _remainingSeconds = _presetMinutes * 60;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final mins = (_remainingSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (_remainingSeconds % 60).toString().padLeft(2, '0');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: widget.accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: widget.accent.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.timer_outlined, size: 20, color: widget.accent),
          const SizedBox(width: 8),
          Text(
            '$mins:$secs',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: cs.onSurface,
            ),
          ),
          const SizedBox(width: 12),
          if (widget.activeTaskTitle != null)
            Expanded(
              child: Text(
                '当前专注：${widget.activeTaskTitle}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  color: cs.onSurface.withValues(alpha: 0.72),
                ),
              ),
            )
          else
            const Spacer(),
          for (final m in const [15, 25, 45]) ...[
            InkWell(
              onTap: () => _selectPreset(m),
              borderRadius: BorderRadius.circular(6),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                decoration: BoxDecoration(
                  color: _presetMinutes == m
                      ? widget.accent.withValues(alpha: 0.18)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${m}m',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: _presetMinutes == m
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: _presetMinutes == m
                        ? widget.accent
                        : cs.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
          ],
          const SizedBox(width: 6),
          FilledButton.icon(
            onPressed: _toggleRun,
            style: FilledButton.styleFrom(
              backgroundColor: widget.accent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              minimumSize: Size.zero,
            ),
            icon: Icon(
              _running ? Icons.pause_rounded : Icons.play_arrow_rounded,
              size: 17,
            ),
            label: Text(
              _running ? '暂停' : '开始专注',
              style: const TextStyle(fontSize: 13),
            ),
          ),
          const SizedBox(width: 4),
          Tooltip(
            message: '重置计时',
            child: IconButton(
              onPressed: _reset,
              icon: Icon(
                Icons.refresh_rounded,
                size: 18,
                color: cs.onSurface.withValues(alpha: 0.65),
              ),
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              padding: EdgeInsets.zero,
            ),
          ),
        ],
      ),
    );
  }
}
