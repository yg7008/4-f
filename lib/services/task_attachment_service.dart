import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

import 'task_image_service.dart';

enum AttachmentKind {
  video,
  audio,
  pdf,
  doc,
  sheet,
  slide,
  archive,
  other,
}

class PickedAttachmentsResult {
  final List<String> imagePaths;
  final List<String> attachmentPaths;

  const PickedAttachmentsResult({
    this.imagePaths = const [],
    this.attachmentPaths = const [],
  });

  bool get isEmpty => imagePaths.isEmpty && attachmentPaths.isEmpty;
}

class TaskAttachmentService {
  TaskAttachmentService._();
  static final TaskAttachmentService instance = TaskAttachmentService._();

  static const _uuid = Uuid();

  static const _imageExts = <String>{
    '.png',
    '.jpg',
    '.jpeg',
    '.webp',
    '.gif',
    '.bmp',
  };
  static const _videoExts = <String>{
    '.mp4',
    '.mov',
    '.mkv',
    '.avi',
    '.webm',
    '.wmv',
    '.flv',
    '.m4v',
  };
  static const _audioExts = <String>{
    '.mp3',
    '.wav',
    '.m4a',
    '.aac',
    '.ogg',
    '.flac',
  };
  static const _pdfExts = <String>{'.pdf'};
  static const _docExts = <String>{'.doc', '.docx', '.txt', '.md', '.rtf'};
  static const _sheetExts = <String>{'.xls', '.xlsx', '.csv'};
  static const _slideExts = <String>{'.ppt', '.pptx'};
  static const _archiveExts = <String>{'.zip', '.rar', '.7z', '.tar', '.gz'};

  bool get supportsRevealInFolder =>
      !kIsWeb && (Platform.isWindows || Platform.isMacOS);

  Future<Directory> _ensureAttachmentDir() async {
    final baseDir = await getApplicationSupportDirectory();
    final dir = Directory(
      '${baseDir.path}${Platform.pathSeparator}task_attachments',
    );
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<Directory> _ensureImageDir() async {
    final baseDir = await getApplicationSupportDirectory();
    final dir = Directory('${baseDir.path}${Platform.pathSeparator}task_images');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  String _rawFileName(String path) {
    final normalized = path.replaceAll('\\', '/');
    final idx = normalized.lastIndexOf('/');
    return idx == -1 ? normalized : normalized.substring(idx + 1);
  }

  String _extensionOf(String path) {
    final name = _rawFileName(path);
    final dot = name.lastIndexOf('.');
    if (dot <= 0) return '';
    return name.substring(dot).toLowerCase();
  }

  String _sanitizeFileName(String name) {
    final cleaned = name.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_').trim();
    if (cleaned.isEmpty) return 'attachment';
    return cleaned.length > 120 ? cleaned.substring(cleaned.length - 120) : cleaned;
  }

  bool isImagePath(String path) => _imageExts.contains(_extensionOf(path));

  AttachmentKind classify(String path) {
    final ext = _extensionOf(path);
    if (_videoExts.contains(ext)) return AttachmentKind.video;
    if (_audioExts.contains(ext)) return AttachmentKind.audio;
    if (_pdfExts.contains(ext)) return AttachmentKind.pdf;
    if (_docExts.contains(ext)) return AttachmentKind.doc;
    if (_sheetExts.contains(ext)) return AttachmentKind.sheet;
    if (_slideExts.contains(ext)) return AttachmentKind.slide;
    if (_archiveExts.contains(ext)) return AttachmentKind.archive;
    return AttachmentKind.other;
  }

  /// Returns a clean user-facing filename (stripping the managed UUID prefix).
  String displayName(String path) {
    final raw = _rawFileName(path);
    final sep = raw.indexOf('__');
    if (sep > 0 && sep + 2 < raw.length) {
      return raw.substring(sep + 2);
    }
    return raw;
  }

  String extensionLabel(String path) {
    final ext = _extensionOf(path);
    if (ext.isEmpty) return 'FILE';
    return ext.substring(1).toUpperCase();
  }

  String formatFileSize(String path) {
    if (kIsWeb) return '';
    try {
      final file = File(path);
      if (!file.existsSync()) return '文件缺失';
      final bytes = file.lengthSync();
      if (bytes < 1024) return '$bytes B';
      if (bytes < 1024 * 1024) {
        return '${(bytes / 1024).toStringAsFixed(1)} KB';
      }
      if (bytes < 1024 * 1024 * 1024) {
        return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
      }
      return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
    } catch (_) {
      return '';
    }
  }

  Future<String?> _copyFileToManagedAttachments(String sourcePath) async {
    try {
      final source = File(sourcePath);
      if (!await source.exists()) return null;
      final dir = await _ensureAttachmentDir();
      final safeName = _sanitizeFileName(_rawFileName(sourcePath));
      final prefix = _uuid.v4().substring(0, 8);
      final targetPath =
          '${dir.path}${Platform.pathSeparator}${prefix}__$safeName';
      await source.copy(targetPath);
      return targetPath;
    } catch (e) {
      debugPrint('Failed to copy attachment into storage: $e');
      return null;
    }
  }

  Future<String?> _copyFileToManagedImages(String sourcePath) async {
    try {
      final source = File(sourcePath);
      if (!await source.exists()) return null;
      final dir = await _ensureImageDir();
      final ext = _extensionOf(sourcePath);
      final safeExt = ext.isEmpty ? '.png' : ext;
      final targetPath =
          '${dir.path}${Platform.pathSeparator}${_uuid.v4()}$safeExt';
      await source.copy(targetPath);
      return targetPath;
    } catch (e) {
      debugPrint('Failed to copy image into storage: $e');
      return null;
    }
  }

  /// Opens native file picker for any videos or general attachments.
  /// Any selected images are automatically routed to `imagePaths` so they
  /// display with inline thumbnail previews.
  Future<PickedAttachmentsResult> pickVideosAndFiles() async {
    if (kIsWeb) return const PickedAttachmentsResult();
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.any,
        allowMultiple: true,
      );
      if (result == null || result.files.isEmpty) {
        return const PickedAttachmentsResult();
      }

      final images = <String>[];
      final attachments = <String>[];

      for (final file in result.files) {
        final path = file.path;
        if (path != null && path.isNotEmpty) {
          if (isImagePath(path)) {
            final copied = await _copyFileToManagedImages(path);
            if (copied != null) images.add(copied);
          } else {
            final copied = await _copyFileToManagedAttachments(path);
            if (copied != null) attachments.add(copied);
          }
        } else if (file.bytes != null && file.bytes!.isNotEmpty) {
          if (isImagePath(file.name)) {
            final dir = await _ensureImageDir();
            final ext = _extensionOf(file.name);
            final targetPath =
                '${dir.path}${Platform.pathSeparator}${_uuid.v4()}${ext.isEmpty ? '.png' : ext}';
            await File(targetPath).writeAsBytes(file.bytes!, flush: true);
            images.add(targetPath);
          } else {
            final dir = await _ensureAttachmentDir();
            final safeName = _sanitizeFileName(file.name);
            final prefix = _uuid.v4().substring(0, 8);
            final targetPath =
                '${dir.path}${Platform.pathSeparator}${prefix}__$safeName';
            await File(targetPath).writeAsBytes(file.bytes!, flush: true);
            attachments.add(targetPath);
          }
        }
      }

      return PickedAttachmentsResult(
        imagePaths: images,
        attachmentPaths: attachments,
      );
    } catch (e) {
      debugPrint('Failed to pick videos/files: $e');
      return const PickedAttachmentsResult();
    }
  }

  /// Pastes screenshots, copied images, or copied videos/files from clipboard.
  Future<PickedAttachmentsResult> pasteFromClipboard() async {
    if (kIsWeb) return const PickedAttachmentsResult();
    if (Platform.isWindows) {
      return _pasteFromWindowsClipboard();
    }
    final imgs = await TaskImageService.instance.pasteImageFromClipboard();
    return PickedAttachmentsResult(imagePaths: imgs);
  }

  Future<PickedAttachmentsResult> _pasteFromWindowsClipboard() async {
    try {
      final imgDir = await _ensureImageDir();
      final targetImagePath =
          '${imgDir.path}${Platform.pathSeparator}${_uuid.v4()}.png';
      final escapedTarget = targetImagePath.replaceAll("'", "''");

      final script = '''
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
if ([System.Windows.Forms.Clipboard]::ContainsImage()) {
  \$img = [System.Windows.Forms.Clipboard]::GetImage()
  if (\$img -ne \$null) {
    \$img.Save('$escapedTarget', [System.Drawing.Imaging.ImageFormat]::Png)
    \$img.Dispose()
    Write-Output 'IMAGE'
  }
} elseif ([System.Windows.Forms.Clipboard]::ContainsFileDropList()) {
  \$files = [System.Windows.Forms.Clipboard]::GetFileDropList()
  foreach (\$f in \$files) {
    if ([System.IO.File]::Exists(\$f)) {
      Write-Output ("FILE:" + \$f)
    }
  }
}
''';

      final result = await Process.run(
        'powershell',
        ['-NoProfile', '-NonInteractive', '-Sta', '-Command', script],
        runInShell: false,
      );

      if (result.exitCode != 0) return const PickedAttachmentsResult();
      final lines = result.stdout
          .toString()
          .split(RegExp(r'\r?\n'))
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();

      if (lines.isEmpty) return const PickedAttachmentsResult();

      if (lines.first == 'IMAGE') {
        final file = File(targetImagePath);
        if (await file.exists() && await file.length() > 0) {
          return PickedAttachmentsResult(imagePaths: [targetImagePath]);
        }
        return const PickedAttachmentsResult();
      }

      final images = <String>[];
      final attachments = <String>[];
      for (final line in lines) {
        if (!line.startsWith('FILE:')) continue;
        final filePath = line.substring(5).trim();
        if (filePath.isEmpty) continue;
        if (isImagePath(filePath)) {
          final copied = await _copyFileToManagedImages(filePath);
          if (copied != null) images.add(copied);
        } else {
          final copied = await _copyFileToManagedAttachments(filePath);
          if (copied != null) attachments.add(copied);
        }
      }
      return PickedAttachmentsResult(
        imagePaths: images,
        attachmentPaths: attachments,
      );
    } catch (e) {
      debugPrint('Failed to paste attachments from Windows clipboard: $e');
      return const PickedAttachmentsResult();
    }
  }

  /// Opens the attachment using the operating system's default viewer/player.
  Future<bool> openAttachment(String path) async {
    if (kIsWeb) return false;
    try {
      final file = File(path);
      if (!await file.exists()) return false;
      if (Platform.isWindows) {
        await Process.start(
          'cmd',
          ['/c', 'start', '', path],
          runInShell: false,
          mode: ProcessStartMode.detached,
        );
        return true;
      }
      if (Platform.isMacOS) {
        await Process.start('open', [path], mode: ProcessStartMode.detached);
        return true;
      }
      if (Platform.isLinux) {
        await Process.start(
          'xdg-open',
          [path],
          mode: ProcessStartMode.detached,
        );
        return true;
      }
      return await launchUrl(
        Uri.file(path),
        mode: LaunchMode.externalApplication,
      );
    } catch (e) {
      debugPrint('Failed to open attachment: $e');
      return false;
    }
  }

  /// Reveals the attachment in Windows Explorer or macOS Finder.
  Future<void> revealInFolder(String path) async {
    if (kIsWeb) return;
    try {
      final file = File(path);
      if (!await file.exists()) return;
      if (Platform.isWindows) {
        await Process.start(
          'explorer',
          ['/select,$path'],
          runInShell: false,
          mode: ProcessStartMode.detached,
        );
      } else if (Platform.isMacOS) {
        await Process.start(
          'open',
          ['-R', path],
          mode: ProcessStartMode.detached,
        );
      }
    } catch (e) {
      debugPrint('Failed to reveal attachment in folder: $e');
    }
  }

  /// Safely deletes files that belong to the managed `task_attachments` folder.
  Future<void> deleteAttachments(Iterable<String> paths) async {
    if (kIsWeb || paths.isEmpty) return;
    try {
      final dir = await _ensureAttachmentDir();
      final managedPrefix = dir.path.toLowerCase();
      for (final path in paths) {
        if (!path.toLowerCase().startsWith(managedPrefix)) continue;
        final file = File(path);
        if (await file.exists()) {
          await file.delete();
        }
      }
    } catch (e) {
      debugPrint('Failed to delete task attachments: $e');
    }
  }
}
