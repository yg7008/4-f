import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/task_attachment_service.dart';
import '../services/task_image_service.dart';

/// Opens a full-screen lightbox viewer for one or more local task images.
Future<void> showTaskImageViewer(
  BuildContext context, {
  required List<String> imagePaths,
  int initialIndex = 0,
  ValueChanged<int>? onDeleteAt,
}) async {
  if (imagePaths.isEmpty) return;
  await showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.86),
    builder: (context) => _TaskImageViewerDialog(
      imagePaths: imagePaths,
      initialIndex: initialIndex.clamp(0, imagePaths.length - 1),
      onDeleteAt: onDeleteAt,
    ),
  );
}

class _TaskImageViewerDialog extends StatefulWidget {
  final List<String> imagePaths;
  final int initialIndex;
  final ValueChanged<int>? onDeleteAt;

  const _TaskImageViewerDialog({
    required this.imagePaths,
    required this.initialIndex,
    this.onDeleteAt,
  });

  @override
  State<_TaskImageViewerDialog> createState() => _TaskImageViewerDialogState();
}

class _TaskImageViewerDialogState extends State<_TaskImageViewerDialog> {
  late List<String> _paths;
  late int _index;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _paths = List<String>.from(widget.imagePaths);
    _index = widget.initialIndex;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _prev() {
    if (_paths.length <= 1) return;
    setState(() {
      _index = (_index - 1 + _paths.length) % _paths.length;
    });
  }

  void _next() {
    if (_paths.length <= 1) return;
    setState(() {
      _index = (_index + 1) % _paths.length;
    });
  }

  void _deleteCurrent() {
    final removedIndex = _index;
    widget.onDeleteAt?.call(removedIndex);
    setState(() {
      _paths.removeAt(removedIndex);
      if (_paths.isEmpty) {
        Navigator.of(context).pop();
        return;
      }
      if (_index >= _paths.length) {
        _index = _paths.length - 1;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_paths.isEmpty) return const SizedBox.shrink();
    final currentPath = _paths[_index];
    final file = File(currentPath);

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: (_, event) {
        if (event is! KeyDownEvent) return KeyEventResult.ignored;
        if (event.logicalKey == LogicalKeyboardKey.escape) {
          Navigator.of(context).pop();
          return KeyEventResult.handled;
        }
        if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
          _prev();
          return KeyEventResult.handled;
        }
        if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
          _next();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(24),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Dismiss when tapping backdrop outside image
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () => Navigator.of(context).pop(),
              ),
            ),
            // Zoomable image
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.88,
                maxHeight: MediaQuery.of(context).size.height * 0.84,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  color: const Color(0xFF141416),
                  child: InteractiveViewer(
                    minScale: 0.6,
                    maxScale: 5.0,
                    child: file.existsSync()
                        ? Image.file(
                            file,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) => _brokenPlaceholder(),
                          )
                        : _brokenPlaceholder(),
                  ),
                ),
              ),
            ),
            // Top bar
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Row(
                children: [
                  if (_paths.length > 1)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${_index + 1} / ${_paths.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  const Spacer(),
                  if (widget.onDeleteAt != null)
                    _viewerIconButton(
                      icon: Icons.delete_outline_rounded,
                      tooltip: '移除图片',
                      color: const Color(0xFFFF6B6B),
                      onTap: _deleteCurrent,
                    ),
                  const SizedBox(width: 8),
                  _viewerIconButton(
                    icon: Icons.close_rounded,
                    tooltip: '关闭 (Esc)',
                    onTap: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            // Prev / Next arrows
            if (_paths.length > 1) ...[
              Positioned(
                left: 8,
                child: _viewerIconButton(
                  icon: Icons.chevron_left_rounded,
                  tooltip: '上一张',
                  size: 28,
                  onTap: _prev,
                ),
              ),
              Positioned(
                right: 8,
                child: _viewerIconButton(
                  icon: Icons.chevron_right_rounded,
                  tooltip: '下一张',
                  size: 28,
                  onTap: _next,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _viewerIconButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    Color color = Colors.white,
    double size = 20,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.black.withValues(alpha: 0.65),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(9),
            child: Icon(icon, color: color, size: size),
          ),
        ),
      ),
    );
  }

  Widget _brokenPlaceholder() {
    return const SizedBox(
      width: 320,
      height: 220,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.broken_image_outlined, color: Colors.white54, size: 42),
            SizedBox(height: 10),
            Text(
              '图片文件不存在或无法读取',
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

/// Reusable media & file attachment section for task drawers and edit screens.
class TaskImageAttachmentsEditor extends StatelessWidget {
  final List<String> imagePaths;
  final List<String> attachmentPaths;
  final Color accentColor;
  final bool isBusy;
  final VoidCallback onPickImages;
  final VoidCallback? onPickAttachments;
  final VoidCallback? onPasteImage;
  final ValueChanged<int> onRemoveAt;
  final ValueChanged<int>? onRemoveAttachmentAt;
  final double thumbnailSize;

  const TaskImageAttachmentsEditor({
    super.key,
    required this.imagePaths,
    required this.accentColor,
    required this.onPickImages,
    required this.onRemoveAt,
    this.attachmentPaths = const [],
    this.onPickAttachments,
    this.onPasteImage,
    this.onRemoveAttachmentAt,
    this.isBusy = false,
    this.thumbnailSize = 84,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = cs.brightness == Brightness.dark;
    final showPaste =
        onPasteImage != null &&
        TaskImageService.instance.supportsClipboardImagePaste;
    final totalCount = imagePaths.length + attachmentPaths.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              '图片 / 视频 / 附件',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: cs.onSurface.withValues(alpha: 0.68),
              ),
            ),
            if (totalCount > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$totalCount',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: accentColor,
                  ),
                ),
              ),
            ],
            const Spacer(),
            if (isBusy)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: accentColor,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            if (showPaste)
              _ActionPill(
                icon: Icons.content_paste_rounded,
                label: '粘贴截图/文件',
                accentColor: accentColor,
                onTap: isBusy ? null : onPasteImage,
              ),
            _ActionPill(
              icon: Icons.add_photo_alternate_outlined,
              label: '选择图片',
              accentColor: accentColor,
              onTap: isBusy ? null : onPickImages,
            ),
            if (onPickAttachments != null)
              _ActionPill(
                icon: Icons.attach_file_rounded,
                label: '视频 / 文件',
                accentColor: accentColor,
                onTap: isBusy ? null : onPickAttachments,
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (totalCount == 0)
          InkWell(
            onTap: isBusy ? null : (onPickAttachments ?? onPickImages),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(
                color: cs.onSurface.withValues(alpha: isDark ? 0.04 : 0.03),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: cs.onSurface.withValues(alpha: isDark ? 0.11 : 0.13),
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.perm_media_outlined,
                    size: 17,
                    color: cs.onSurface.withValues(alpha: 0.45),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      showPaste
                          ? '支持 Ctrl+V 粘贴截图/文件，或点击添加图片、视频与文档'
                          : '点击添加图片、视频或本地文档附件',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: cs.onSurface.withValues(alpha: 0.52),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          )
        else ...[
          if (imagePaths.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: List.generate(imagePaths.length, (index) {
                final path = imagePaths[index];
                final file = File(path);
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    InkWell(
                      onTap: () => showTaskImageViewer(
                        context,
                        imagePaths: imagePaths,
                        initialIndex: index,
                        onDeleteAt: onRemoveAt,
                      ),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        width: thumbnailSize,
                        height: thumbnailSize,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: cs.onSurface.withValues(
                              alpha: isDark ? 0.14 : 0.16,
                            ),
                          ),
                          color: cs.onSurface.withValues(alpha: 0.05),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: file.existsSync()
                            ? Image.file(
                                file,
                                fit: BoxFit.cover,
                                cacheWidth: (thumbnailSize * 2).round(),
                                errorBuilder: (_, __, ___) => Icon(
                                  Icons.broken_image_outlined,
                                  size: 22,
                                  color: cs.onSurface.withValues(alpha: 0.4),
                                ),
                              )
                            : Icon(
                                Icons.broken_image_outlined,
                                size: 22,
                                color: cs.onSurface.withValues(alpha: 0.4),
                              ),
                      ),
                    ),
                    Positioned(
                      top: -6,
                      right: -6,
                      child: Tooltip(
                        message: '移除图片',
                        child: GestureDetector(
                          onTap: () => onRemoveAt(index),
                          child: Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.72),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: cs.surface,
                                width: 1.5,
                              ),
                            ),
                            child: const Icon(
                              Icons.close_rounded,
                              size: 12,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              }),
            ),
          if (imagePaths.isNotEmpty && attachmentPaths.isNotEmpty)
            const SizedBox(height: 10),
          if (attachmentPaths.isNotEmpty)
            Column(
              children: List.generate(attachmentPaths.length, (index) {
                final path = attachmentPaths[index];
                return Padding(
                  padding: EdgeInsets.only(
                    bottom: index == attachmentPaths.length - 1 ? 0 : 6,
                  ),
                  child: _AttachmentFileRow(
                    path: path,
                    onRemove: onRemoveAttachmentAt != null
                        ? () => onRemoveAttachmentAt!(index)
                        : null,
                  ),
                );
              }),
            ),
        ],
      ],
    );
  }
}

class _AttachmentFileRow extends StatelessWidget {
  final String path;
  final VoidCallback? onRemove;

  const _AttachmentFileRow({required this.path, this.onRemove});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = cs.brightness == Brightness.dark;
    final service = TaskAttachmentService.instance;
    final kind = service.classify(path);
    final style = _attachmentStyle(kind);
    final name = service.displayName(path);
    final ext = service.extensionLabel(path);
    final size = service.formatFileSize(path);

    return InkWell(
      onTap: () async {
        final ok = await service.openAttachment(path);
        if (!ok && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('无法打开该附件，文件可能已被移动或删除'),
              duration: Duration(seconds: 2),
            ),
          );
        }
      },
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: cs.onSurface.withValues(alpha: isDark ? 0.05 : 0.035),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: cs.onSurface.withValues(alpha: isDark ? 0.11 : 0.13),
            width: 0.8,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: style.color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(style.icon, size: 18, color: style.color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: cs.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    size.isEmpty ? ext : '$ext · $size',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: cs.onSurface.withValues(alpha: 0.55),
                    ),
                  ),
                ],
              ),
            ),
            if (service.supportsRevealInFolder)
              Tooltip(
                message: '在文件夹中显示',
                child: InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () => service.revealInFolder(path),
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Icon(
                      Icons.folder_open_rounded,
                      size: 16,
                      color: cs.onSurface.withValues(alpha: 0.58),
                    ),
                  ),
                ),
              ),
            if (onRemove != null)
              Tooltip(
                message: '移除附件',
                child: InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: onRemove,
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Icon(
                      Icons.close_rounded,
                      size: 16,
                      color: cs.onSurface.withValues(alpha: 0.58),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AttachmentStyle {
  final IconData icon;
  final Color color;
  const _AttachmentStyle(this.icon, this.color);
}

_AttachmentStyle _attachmentStyle(AttachmentKind kind) {
  switch (kind) {
    case AttachmentKind.video:
      return const _AttachmentStyle(
        Icons.play_circle_fill_rounded,
        Color(0xFF9B59B6),
      );
    case AttachmentKind.audio:
      return const _AttachmentStyle(
        Icons.audiotrack_rounded,
        Color(0xFF1ABC9C),
      );
    case AttachmentKind.pdf:
      return const _AttachmentStyle(
        Icons.picture_as_pdf_rounded,
        Color(0xFFE74C3C),
      );
    case AttachmentKind.doc:
      return const _AttachmentStyle(
        Icons.description_rounded,
        Color(0xFF3498DB),
      );
    case AttachmentKind.sheet:
      return const _AttachmentStyle(
        Icons.table_chart_rounded,
        Color(0xFF27AE60),
      );
    case AttachmentKind.slide:
      return const _AttachmentStyle(
        Icons.slideshow_rounded,
        Color(0xFFE67E22),
      );
    case AttachmentKind.archive:
      return const _AttachmentStyle(
        Icons.folder_zip_rounded,
        Color(0xFFF39C12),
      );
    case AttachmentKind.other:
      return const _AttachmentStyle(
        Icons.insert_drive_file_rounded,
        Color(0xFF607D8B),
      );
  }
}

class _ActionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color accentColor;
  final VoidCallback? onTap;

  const _ActionPill({
    required this.icon,
    required this.label,
    required this.accentColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: accentColor.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(
            color: accentColor.withValues(alpha: 0.25),
            width: 0.7,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13.5, color: accentColor),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: cs.brightness == Brightness.dark
                    ? accentColor
                    : accentColor.withValues(alpha: 0.92),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact clickable thumbnail & file chip strip for task cards in quadrant lists.
class TaskImagePreviewStrip extends StatelessWidget {
  final List<String> imagePaths;
  final List<String> attachmentPaths;
  final double thumbSize;
  final int maxVisible;
  final int maxAttachmentsVisible;

  const TaskImagePreviewStrip({
    super.key,
    required this.imagePaths,
    this.attachmentPaths = const [],
    this.thumbSize = 38,
    this.maxVisible = 3,
    this.maxAttachmentsVisible = 2,
  });

  @override
  Widget build(BuildContext context) {
    if (imagePaths.isEmpty && attachmentPaths.isEmpty) {
      return const SizedBox.shrink();
    }
    final cs = Theme.of(context).colorScheme;
    final visibleImages =
        imagePaths.length > maxVisible ? maxVisible : imagePaths.length;
    final remainingImages = imagePaths.length - visibleImages;

    final visibleAttachments = attachmentPaths.length > maxAttachmentsVisible
        ? maxAttachmentsVisible
        : attachmentPaths.length;
    final remainingAttachments = attachmentPaths.length - visibleAttachments;
    final service = TaskAttachmentService.instance;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (imagePaths.isNotEmpty)
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (int i = 0; i < visibleImages; i++)
                GestureDetector(
                  onTap: () => showTaskImageViewer(
                    context,
                    imagePaths: imagePaths,
                    initialIndex: i,
                  ),
                  child: Container(
                    width: thumbSize,
                    height: thumbSize,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(
                        color: cs.onSurface.withValues(alpha: 0.14),
                        width: 0.8,
                      ),
                      color: cs.onSurface.withValues(alpha: 0.05),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: File(imagePaths[i]).existsSync()
                        ? Image.file(
                            File(imagePaths[i]),
                            fit: BoxFit.cover,
                            cacheWidth: (thumbSize * 2).round(),
                            errorBuilder: (_, __, ___) => Icon(
                              Icons.image_outlined,
                              size: 16,
                              color: cs.onSurface.withValues(alpha: 0.45),
                            ),
                          )
                        : Icon(
                            Icons.broken_image_outlined,
                            size: 16,
                            color: cs.onSurface.withValues(alpha: 0.45),
                          ),
                  ),
                ),
              if (remainingImages > 0)
                GestureDetector(
                  onTap: () => showTaskImageViewer(
                    context,
                    imagePaths: imagePaths,
                    initialIndex: visibleImages,
                  ),
                  child: Container(
                    height: thumbSize,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(7),
                      color: cs.onSurface.withValues(alpha: 0.08),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '+$remainingImages',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: cs.onSurface.withValues(alpha: 0.72),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        if (imagePaths.isNotEmpty && attachmentPaths.isNotEmpty)
          const SizedBox(height: 5),
        if (attachmentPaths.isNotEmpty)
          Wrap(
            spacing: 6,
            runSpacing: 5,
            children: [
              for (int i = 0; i < visibleAttachments; i++)
                Builder(
                  builder: (context) {
                    final path = attachmentPaths[i];
                    final style = _attachmentStyle(service.classify(path));
                    final name = service.displayName(path);
                    return GestureDetector(
                      onTap: () => service.openAttachment(path),
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 168),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3.5,
                        ),
                        decoration: BoxDecoration(
                          color: style.color.withValues(alpha: 0.11),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: style.color.withValues(alpha: 0.28),
                            width: 0.6,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(style.icon, size: 13, color: style.color),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: cs.onSurface.withValues(alpha: 0.85),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              if (remainingAttachments > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3.5,
                  ),
                  decoration: BoxDecoration(
                    color: cs.onSurface.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '+$remainingAttachments 附件',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: cs.onSurface.withValues(alpha: 0.68),
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
