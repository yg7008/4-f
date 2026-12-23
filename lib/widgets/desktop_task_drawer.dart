import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/quadrant_enum.dart';
import '../models/task_models.dart';
import '../providers/quadrant_names_provider.dart';
import '../providers/task_provider.dart';
import '../services/task_attachment_service.dart';
import '../services/task_image_service.dart';
import 'task_image_attachments.dart';

class DesktopTaskDrawer extends ConsumerStatefulWidget {
  final Task? task;
  final Quadrant initialQuadrant;
  final VoidCallback onClose;
  final ValueChanged<Task>? onDelete;

  const DesktopTaskDrawer({
    super.key,
    this.task,
    required this.initialQuadrant,
    required this.onClose,
    this.onDelete,
  });

  @override
  ConsumerState<DesktopTaskDrawer> createState() => _DesktopTaskDrawerState();
}

class _DesktopTaskDrawerState extends ConsumerState<DesktopTaskDrawer> {
  late TextEditingController _titleController;
  late TextEditingController _notesController;
  late FocusNode _titleFocusNode;
  late Quadrant _quadrant;
  DateTime? _dueDate;
  late List<String> _imagePaths;
  late List<String> _attachmentPaths;
  String? _titleError;
  bool _saving = false;
  bool _pastingImage = false;

  bool get _isEditing => widget.task != null;

  @override
  void initState() {
    super.initState();
    _titleFocusNode = FocusNode();
    _initFromWidget();
    if (!_isEditing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _titleFocusNode.requestFocus();
      });
    }
  }

  void _initFromWidget() {
    _titleController = TextEditingController(text: widget.task?.title ?? '');
    _notesController = TextEditingController(text: widget.task?.notes ?? '');
    _quadrant = widget.task?.quadrant ?? widget.initialQuadrant;
    _dueDate = widget.task?.dueDate;
    _imagePaths = List<String>.from(widget.task?.imagePaths ?? const []);
    _attachmentPaths = List<String>.from(
      widget.task?.attachmentPaths ?? const [],
    );
    _titleError = null;
  }

  @override
  void didUpdateWidget(covariant DesktopTaskDrawer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.task?.id != widget.task?.id ||
        oldWidget.initialQuadrant != widget.initialQuadrant &&
            widget.task == null) {
      _titleController.text = widget.task?.title ?? '';
      _notesController.text = widget.task?.notes ?? '';
      _quadrant = widget.task?.quadrant ?? widget.initialQuadrant;
      _dueDate = widget.task?.dueDate;
      _imagePaths = List<String>.from(widget.task?.imagePaths ?? const []);
      _attachmentPaths = List<String>.from(
        widget.task?.attachmentPaths ?? const [],
      );
      _titleError = null;
      if (!_isEditing) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _titleFocusNode.requestFocus();
        });
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    _titleFocusNode.dispose();
    super.dispose();
  }

  Future<void> _pickImages() async {
    if (_pastingImage) return;
    setState(() => _pastingImage = true);
    try {
      final added = await TaskImageService.instance.pickImages();
      if (!mounted || added.isEmpty) return;
      setState(() {
        _imagePaths = [..._imagePaths, ...added];
      });
    } finally {
      if (mounted) setState(() => _pastingImage = false);
    }
  }

  Future<void> _pickAttachments() async {
    if (_pastingImage) return;
    setState(() => _pastingImage = true);
    try {
      final res = await TaskAttachmentService.instance.pickVideosAndFiles();
      if (!mounted || res.isEmpty) return;
      setState(() {
        if (res.imagePaths.isNotEmpty) {
          _imagePaths = [..._imagePaths, ...res.imagePaths];
        }
        if (res.attachmentPaths.isNotEmpty) {
          _attachmentPaths = [..._attachmentPaths, ...res.attachmentPaths];
        }
      });
    } finally {
      if (mounted) setState(() => _pastingImage = false);
    }
  }

  Future<void> _pasteImage({bool silentIfEmpty = false}) async {
    if (_pastingImage) return;
    setState(() => _pastingImage = true);
    try {
      final res = await TaskAttachmentService.instance.pasteFromClipboard();
      if (!mounted) return;
      if (!res.isEmpty) {
        setState(() {
          if (res.imagePaths.isNotEmpty) {
            _imagePaths = [..._imagePaths, ...res.imagePaths];
          }
          if (res.attachmentPaths.isNotEmpty) {
            _attachmentPaths = [..._attachmentPaths, ...res.attachmentPaths];
          }
        });
        HapticFeedback.lightImpact();
      } else if (!silentIfEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('剪贴板中没有检测到图片、视频或文件'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _pastingImage = false);
    }
  }

  Future<void> _tryPasteImageOnShortcut() async {
    if (!TaskImageService.instance.supportsClipboardImagePaste ||
        _pastingImage) {
      return;
    }
    // If clipboard has plain text, let normal text pasting work untouched.
    final textData = await Clipboard.getData(Clipboard.kTextPlain);
    if (textData?.text != null && textData!.text!.isNotEmpty) {
      return;
    }
    await _pasteImage(silentIfEmpty: true);
  }

  Future<void> _save() async {
    if (_saving) return;
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _titleError = '请输入任务标题');
      _titleFocusNode.requestFocus();
      return;
    }

    setState(() {
      _saving = true;
      _titleError = null;
    });

    final notes = _notesController.text.trim();
    final notifier = ref.read(taskProvider.notifier);

    try {
      if (_isEditing) {
        final existing = widget.task!;
        await notifier.updateTask(
          Task(
            id: existing.id,
            title: title,
            notes: notes.isEmpty ? null : notes,
            quadrant: _quadrant,
            dueDate: _dueDate,
            isCompleted: existing.isCompleted,
            createdAt: existing.createdAt,
            updatedAt: DateTime.now(),
            imagePaths: _imagePaths,
            attachmentPaths: _attachmentPaths,
          ),
        );
      } else {
        await notifier.addTask(
          title: title,
          notes: notes.isEmpty ? null : notes,
          quadrant: _quadrant,
          dueDate: _dueDate,
          imagePaths: _imagePaths,
          attachmentPaths: _attachmentPaths,
        );
      }
      HapticFeedback.lightImpact();
      if (mounted) widget.onClose();
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  void _setQuickDate(int dayOffset, {int defaultHour = 18}) {
    final now = DateTime.now();
    final base = DateTime(now.year, now.month, now.day).add(
      Duration(days: dayOffset),
    );
    int hour = _dueDate?.hour ?? defaultHour;
    int minute = _dueDate?.minute ?? 0;
    if (dayOffset == 0 && _dueDate == null && now.hour >= defaultHour) {
      hour = (now.hour + 1).clamp(0, 23);
    }
    setState(() {
      _dueDate = DateTime(base.year, base.month, base.day, hour, minute);
    });
  }

  Future<void> _pickCustomDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
      locale: const Locale('zh', 'CN'),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _dueDate = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _dueDate?.hour ?? 18,
        _dueDate?.minute ?? 0,
      );
    });
  }

  Future<void> _pickCustomTime() async {
    final initial = _dueDate != null
        ? TimeOfDay(hour: _dueDate!.hour, minute: _dueDate!.minute)
        : const TimeOfDay(hour: 18, minute: 0);
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
    );
    if (picked == null || !mounted) return;
    final base = _dueDate ?? DateTime.now();
    setState(() {
      _dueDate = DateTime(
        base.year,
        base.month,
        base.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  String _formatDateLabel(DateTime dt) {
    final now = DateTime.now();
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    if (dt.year == now.year) {
      return '${dt.month}月${dt.day}日 $hh:$mm';
    }
    return '${dt.year}年${dt.month}月${dt.day}日 $hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = cs.brightness == Brightness.dark;
    final quadrantNames = ref.watch(quadrantNamesProvider);
    final qColor = _quadrant.color;

    return Focus(
      onKeyEvent: (node, event) {
        if (event is! KeyDownEvent) return KeyEventResult.ignored;
        final isCtrl = HardwareKeyboard.instance.isControlPressed ||
            HardwareKeyboard.instance.isMetaPressed;
        if (event.logicalKey == LogicalKeyboardKey.escape) {
          widget.onClose();
          return KeyEventResult.handled;
        }
        if (isCtrl && event.logicalKey == LogicalKeyboardKey.enter) {
          _save();
          return KeyEventResult.handled;
        }
        if (isCtrl && event.logicalKey == LogicalKeyboardKey.keyV) {
          _tryPasteImageOnShortcut();
          return KeyEventResult.ignored;
        }
        return KeyEventResult.ignored;
      },
      child: Container(
        width: 390,
        decoration: BoxDecoration(
          color: cs.surface,
          border: Border(
            left: BorderSide(
              color: cs.onSurface.withValues(alpha: isDark ? 0.10 : 0.14),
              width: 1,
            ),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.10),
              blurRadius: 24,
              offset: const Offset(-6, 0),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top accent strip
            Container(height: 3, color: qColor),
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 12, 12),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: qColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      _isEditing ? '编辑任务' : '新建任务',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: qColor,
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (_isEditing && widget.onDelete != null)
                    Tooltip(
                      message: '删除任务',
                      child: IconButton(
                        onPressed: () {
                          final task = widget.task!;
                          widget.onClose();
                          widget.onDelete!(task);
                        },
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          size: 19,
                          color: cs.error,
                        ),
                      ),
                    ),
                  Tooltip(
                    message: '关闭 (Esc)',
                    child: IconButton(
                      onPressed: widget.onClose,
                      icon: Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: cs.onSurface.withValues(alpha: 0.65),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Divider(
              height: 1,
              color: cs.onSurface.withValues(alpha: 0.08),
            ),
            // Form body
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sectionLabel('任务标题', cs),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _titleController,
                      focusNode: _titleFocusNode,
                      maxLines: 2,
                      minLines: 1,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        color: cs.onSurface,
                      ),
                      decoration: InputDecoration(
                        hintText: '要做什么？',
                        errorText: _titleError,
                        filled: true,
                        fillColor: cs.onSurface.withValues(
                          alpha: isDark ? 0.05 : 0.04,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(
                            color: cs.onSurface.withValues(alpha: 0.12),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(
                            color: cs.onSurface.withValues(alpha: 0.12),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: qColor, width: 1.5),
                        ),
                      ),
                      onChanged: (_) {
                        if (_titleError != null) {
                          setState(() => _titleError = null);
                        }
                      },
                    ),
                    const SizedBox(height: 18),
                    _sectionLabel('备注详情', cs),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _notesController,
                      maxLines: 5,
                      minLines: 3,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.45,
                        color: cs.onSurface,
                      ),
                      decoration: InputDecoration(
                        hintText: '补充上下文、关键步骤或链接…',
                        filled: true,
                        fillColor: cs.onSurface.withValues(
                          alpha: isDark ? 0.05 : 0.04,
                        ),
                        contentPadding: const EdgeInsets.all(14),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(
                            color: cs.onSurface.withValues(alpha: 0.12),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(
                            color: cs.onSurface.withValues(alpha: 0.12),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: qColor, width: 1.5),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    TaskImageAttachmentsEditor(
                      imagePaths: _imagePaths,
                      attachmentPaths: _attachmentPaths,
                      accentColor: qColor,
                      isBusy: _pastingImage,
                      thumbnailSize: 78,
                      onPickImages: _pickImages,
                      onPickAttachments: _pickAttachments,
                      onPasteImage: () => _pasteImage(silentIfEmpty: false),
                      onRemoveAt: (index) {
                        setState(() {
                          _imagePaths = List<String>.from(_imagePaths)
                            ..removeAt(index);
                        });
                      },
                      onRemoveAttachmentAt: (index) {
                        setState(() {
                          _attachmentPaths = List<String>.from(_attachmentPaths)
                            ..removeAt(index);
                        });
                      },
                    ),
                    const SizedBox(height: 18),
                    _sectionLabel('所属象限', cs),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: Quadrant.values.map((q) {
                        final selected = q == _quadrant;
                        final name = quadrantNames[q] ?? q.title;
                        return InkWell(
                          onTap: () => setState(() => _quadrant = q),
                          borderRadius: BorderRadius.circular(10),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 140),
                            width: 170,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? q.color.withValues(alpha: 0.14)
                                  : cs.onSurface.withValues(alpha: 0.04),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: selected
                                    ? q.color
                                    : cs.onSurface.withValues(alpha: 0.12),
                                width: selected ? 1.4 : 0.8,
                              ),
                            ),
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
                                Expanded(
                                  child: Text(
                                    '${q.shortTag} $name',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: selected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: selected ? q.color : cs.onSurface,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 18),
                    _sectionLabel('截止时间', cs),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _dateChip('今天', () => _setQuickDate(0), cs),
                        _dateChip('明天', () => _setQuickDate(1), cs),
                        _dateChip('后天', () => _setQuickDate(2), cs),
                        _dateChip('下周', () => _setQuickDate(7), cs),
                        _dateChip('选日期', _pickCustomDate, cs,
                            icon: Icons.calendar_today_rounded),
                        _dateChip('选时间', _pickCustomTime, cs,
                            icon: Icons.schedule_rounded),
                      ],
                    ),
                    if (_dueDate != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: qColor.withValues(alpha: 0.09),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: qColor.withValues(alpha: 0.30),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.event_available_rounded,
                                size: 17, color: qColor),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _formatDateLabel(_dueDate!),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: cs.onSurface,
                                ),
                              ),
                            ),
                            InkWell(
                              onTap: () => setState(() => _dueDate = null),
                              borderRadius: BorderRadius.circular(6),
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 16,
                                  color: cs.onSurface.withValues(alpha: 0.55),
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
            ),
            // Footer actions
            Divider(
              height: 1,
              color: cs.onSurface.withValues(alpha: 0.08),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
              child: Row(
                children: [
                  Text(
                    'Ctrl + Enter 保存',
                    style: TextStyle(
                      fontSize: 12,
                      color: cs.onSurface.withValues(alpha: 0.45),
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: widget.onClose,
                    child: const Text('取消', style: TextStyle(fontSize: 14)),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    style: FilledButton.styleFrom(
                      backgroundColor: qColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 11,
                      ),
                    ),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: Text(
                      _isEditing ? '保存修改' : '创建任务',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(String text, ColorScheme cs) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: cs.onSurface.withValues(alpha: 0.65),
      ),
    );
  }

  Widget _dateChip(
    String label,
    VoidCallback onTap,
    ColorScheme cs, {
    IconData? icon,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: cs.onSurface.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: cs.onSurface.withValues(alpha: 0.12),
            width: 0.7,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: cs.onSurface.withValues(alpha: 0.7)),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: cs.onSurface.withValues(alpha: 0.85),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
