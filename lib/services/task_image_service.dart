import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

class TaskImageService {
  TaskImageService._();
  static final TaskImageService instance = TaskImageService._();

  static const _uuid = Uuid();
  static const _supportedExtensions = <String>{
    '.png',
    '.jpg',
    '.jpeg',
    '.webp',
    '.gif',
    '.bmp',
  };

  bool get supportsClipboardImagePaste =>
      !kIsWeb && (Platform.isWindows || Platform.isMacOS);

  Future<Directory> _ensureStorageDir() async {
    final baseDir = await getApplicationSupportDirectory();
    final dir = Directory('${baseDir.path}${Platform.pathSeparator}task_images');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  String _extensionOf(String path) {
    final normalized = path.replaceAll('\\', '/');
    final dotIndex = normalized.lastIndexOf('.');
    final slashIndex = normalized.lastIndexOf('/');
    if (dotIndex == -1 || dotIndex < slashIndex) return '.png';
    final ext = normalized.substring(dotIndex).toLowerCase();
    return _supportedExtensions.contains(ext) ? ext : '.png';
  }

  bool _isSupportedImagePath(String path) {
    final normalized = path.replaceAll('\\', '/');
    final dotIndex = normalized.lastIndexOf('.');
    final slashIndex = normalized.lastIndexOf('/');
    if (dotIndex == -1 || dotIndex < slashIndex) return false;
    return _supportedExtensions.contains(
      normalized.substring(dotIndex).toLowerCase(),
    );
  }

  Future<String?> _copyIntoStorage(String sourcePath) async {
    try {
      final source = File(sourcePath);
      if (!await source.exists()) return null;
      final dir = await _ensureStorageDir();
      final ext = _extensionOf(sourcePath);
      final targetPath = '${dir.path}${Platform.pathSeparator}${_uuid.v4()}$ext';
      await source.copy(targetPath);
      return targetPath;
    } catch (e) {
      debugPrint('Failed to copy image into storage: $e');
      return null;
    }
  }

  /// Opens native file picker to select one or more images and copies them
  /// into the app's managed `task_images` directory.
  Future<List<String>> pickImages() async {
    if (kIsWeb) return const [];
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: true,
      );
      if (result == null || result.files.isEmpty) return const [];

      final saved = <String>[];
      for (final file in result.files) {
        final path = file.path;
        if (path != null && path.isNotEmpty) {
          final copied = await _copyIntoStorage(path);
          if (copied != null) saved.add(copied);
        } else if (file.bytes != null && file.bytes!.isNotEmpty) {
          final dir = await _ensureStorageDir();
          final ext = _extensionOf(file.name);
          final targetPath =
              '${dir.path}${Platform.pathSeparator}${_uuid.v4()}$ext';
          await File(targetPath).writeAsBytes(file.bytes!, flush: true);
          saved.add(targetPath);
        }
      }
      return saved;
    } catch (e) {
      debugPrint('Failed to pick images: $e');
      return const [];
    }
  }

  /// Reads an image (screenshot bitmap or copied image file(s)) from the system
  /// clipboard and saves them into `task_images`.
  Future<List<String>> pasteImageFromClipboard() async {
    if (kIsWeb) return const [];
    if (Platform.isWindows) {
      return _pasteFromWindowsClipboard();
    }
    if (Platform.isMacOS) {
      return _pasteFromMacClipboard();
    }
    return const [];
  }

  Future<List<String>> _pasteFromWindowsClipboard() async {
    try {
      final dir = await _ensureStorageDir();
      final targetPath =
          '${dir.path}${Platform.pathSeparator}${_uuid.v4()}.png';
      final escapedTarget = targetPath.replaceAll("'", "''");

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
    Write-Output ("FILE:" + \$f)
  }
}
''';

      final result = await Process.run(
        'powershell',
        ['-NoProfile', '-NonInteractive', '-Sta', '-Command', script],
        runInShell: false,
      );

      if (result.exitCode != 0) return const [];
      final lines = result.stdout
          .toString()
          .split(RegExp(r'\r?\n'))
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();

      if (lines.isEmpty) return const [];

      if (lines.first == 'IMAGE') {
        final file = File(targetPath);
        if (await file.exists() && await file.length() > 0) {
          return [targetPath];
        }
        return const [];
      }

      final saved = <String>[];
      for (final line in lines) {
        if (!line.startsWith('FILE:')) continue;
        final filePath = line.substring(5).trim();
        if (filePath.isEmpty || !_isSupportedImagePath(filePath)) continue;
        final copied = await _copyIntoStorage(filePath);
        if (copied != null) saved.add(copied);
      }
      return saved;
    } catch (e) {
      debugPrint('Failed to paste image from Windows clipboard: $e');
      return const [];
    }
  }

  Future<List<String>> _pasteFromMacClipboard() async {
    try {
      final dir = await _ensureStorageDir();
      final targetPath =
          '${dir.path}${Platform.pathSeparator}${_uuid.v4()}.png';
      final escapedTarget = targetPath.replaceAll('"', '\\"');
      final script =
          'try\n'
          'set pngData to the clipboard as «class PNGf»\n'
          'set outFile to open for access POSIX file "$escapedTarget" with write permission\n'
          'set eof outFile to 0\n'
          'write pngData to outFile\n'
          'close access outFile\n'
          'return "OK"\n'
          'on error\n'
          'return ""\n'
          'end try';
      final result = await Process.run('osascript', ['-e', script]);
      if (result.exitCode == 0 && result.stdout.toString().trim() == 'OK') {
        final file = File(targetPath);
        if (await file.exists() && await file.length() > 0) {
          return [targetPath];
        }
      }
    } catch (e) {
      debugPrint('Failed to paste image from macOS clipboard: $e');
    }
    return const [];
  }

  /// Safely deletes image files that belong to the app's managed storage.
  Future<void> deleteImages(Iterable<String> paths) async {
    if (kIsWeb || paths.isEmpty) return;
    try {
      final dir = await _ensureStorageDir();
      final managedPrefix = dir.path.toLowerCase();
      for (final path in paths) {
        if (!path.toLowerCase().startsWith(managedPrefix)) continue;
        final file = File(path);
        if (await file.exists()) {
          await file.delete();
        }
      }
    } catch (e) {
      debugPrint('Failed to delete task images: $e');
    }
  }
}
