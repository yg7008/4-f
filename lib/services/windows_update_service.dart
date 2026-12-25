import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tray_manager/tray_manager.dart';

class WindowsUpdateRelease {
  final String version;
  final String tagName;
  final String title;
  final String notes;
  final String releasePageUrl;
  final String? installerUrl;
  final String? installerName;
  final String? installerSha256Url;
  final String? portableUrl;
  final DateTime? publishedAt;

  const WindowsUpdateRelease({
    required this.version,
    required this.tagName,
    required this.title,
    required this.notes,
    required this.releasePageUrl,
    this.installerUrl,
    this.installerName,
    this.installerSha256Url,
    this.portableUrl,
    this.publishedAt,
  });

  bool get canOneClickInstall =>
      installerUrl != null && installerUrl!.isNotEmpty;
}

class WindowsUpdateCheckResult {
  final String currentVersion;
  final WindowsUpdateRelease? latestRelease;
  final bool hasUpdate;

  const WindowsUpdateCheckResult({
    required this.currentVersion,
    required this.latestRelease,
    required this.hasUpdate,
  });
}

class WindowsUpdateService {
  WindowsUpdateService({
    this.repoOwner = 'yg7008',
    this.repoName = '4-f',
    this.downloadMirrorPrefixes = const [''],
  });

  static const String _ignoredVersionKey = 'windows_updater_ignored_version';
  static final RegExp _windowsTagPattern = RegExp(
    r'^(?:v|windows-)(\d+\.\d+\.\d+)$',
  );

  final String repoOwner;
  final String repoName;

  /// Optional URL prefixes prepended to GitHub download URLs for fallback
  /// acceleration mirrors. Empty string means direct GitHub download.
  final List<String> downloadMirrorPrefixes;

  String get _releasesApiUrl =>
      'https://api.github.com/repos/$repoOwner/$repoName/releases?per_page=15';

  String get releasesPageUrl =>
      'https://github.com/$repoOwner/$repoName/releases';

  Future<String> getCurrentVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (info.version.trim().isNotEmpty) {
        return normalizeVersion(info.version);
      }
    } catch (_) {
      // Fallback below.
    }
    return '3.1.0';
  }

  Future<String?> getIgnoredVersion() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_ignoredVersionKey);
  }

  Future<void> setIgnoredVersion(String version) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_ignoredVersionKey, normalizeVersion(version));
  }

  Future<void> clearIgnoredVersion() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_ignoredVersionKey);
  }

  Future<WindowsUpdateCheckResult> checkForUpdate({
    String? currentVersionOverride,
  }) async {
    final currentVersion = normalizeVersion(
      currentVersionOverride ?? await getCurrentVersion(),
    );

    final rawJson = await _fetchText(
      Uri.parse(_releasesApiUrl),
      timeout: const Duration(seconds: 15),
    );
    final decoded = jsonDecode(rawJson);
    if (decoded is! List) {
      throw const FormatException('无法解析 GitHub Releases 返回数据');
    }

    final latest = pickLatestWindowsRelease(
      decoded.whereType<Map<String, dynamic>>().toList(),
    );

    final hasUpdate =
        latest != null && compareVersions(latest.version, currentVersion) > 0;

    return WindowsUpdateCheckResult(
      currentVersion: currentVersion,
      latestRelease: latest,
      hasUpdate: hasUpdate,
    );
  }

  /// Downloads the Windows installer, optionally verifies its SHA-256 hash,
  /// launches Inno Setup in silent upgrade mode, and exits the app cleanly.
  Future<void> downloadAndInstall(
    WindowsUpdateRelease release, {
    void Function(int receivedBytes, int totalBytes)? onProgress,
    void Function()? onVerifying,
    void Function()? onLaunchingInstaller,
  }) async {
    if (!Platform.isWindows) {
      throw UnsupportedError('一键更新仅支持 Windows 平台');
    }
    final installerUrl = release.installerUrl;
    if (installerUrl == null || installerUrl.isEmpty) {
      throw StateError('该版本未提供 Windows 安装包（.exe），请前往发布页手动下载');
    }

    final tempRoot = await getTemporaryDirectory();
    final updateDir = Directory(
      '${tempRoot.path}${Platform.pathSeparator}FocusUpdate',
    );
    if (!await updateDir.exists()) {
      await updateDir.create(recursive: true);
    }

    final fileName =
        release.installerName ?? 'Focus-windows-${release.version}-x64-setup.exe';
    final targetFile = File(
      '${updateDir.path}${Platform.pathSeparator}$fileName',
    );
    if (await targetFile.exists()) {
      await targetFile.delete();
    }

    await _downloadWithFallback(
      installerUrl,
      targetFile,
      onProgress: onProgress,
    );

    if (release.installerSha256Url != null &&
        release.installerSha256Url!.isNotEmpty) {
      onVerifying?.call();
      final expectedHash = await _fetchSha256WithFallback(
        release.installerSha256Url!,
      );
      if (expectedHash != null && expectedHash.isNotEmpty) {
        final actualHash = await computeFileSha256(targetFile);
        if (actualHash.toLowerCase() != expectedHash.toLowerCase()) {
          if (await targetFile.exists()) {
            await targetFile.delete();
          }
          throw StateError('安装包校验失败（SHA-256 不匹配），请重试或手动下载');
        }
      }
    }

    onLaunchingInstaller?.call();

    await Process.start(
      targetFile.path,
      const [
        '/VERYSILENT',
        '/CURRENTUSER',
        '/SUPPRESSMSGBOXES',
        '/NORESTART',
        '/CLOSEAPPLICATIONS',
        '/RESTARTAPPLICATIONS',
      ],
      mode: ProcessStartMode.detached,
    );

    try {
      await trayManager.destroy();
    } catch (_) {
      // Ignore if tray is not active.
    }

    // Give the installer process a brief moment to spawn before exiting.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    exit(0);
  }

  Future<void> _downloadWithFallback(
    String rawUrl,
    File destination, {
    void Function(int receivedBytes, int totalBytes)? onProgress,
  }) async {
    Object? lastError;
    for (final prefix in downloadMirrorPrefixes) {
      final url = prefix.isEmpty ? rawUrl : '$prefix$rawUrl';
      try {
        await _downloadFile(
          Uri.parse(url),
          destination,
          onProgress: onProgress,
        );
        return;
      } catch (e) {
        lastError = e;
        if (await destination.exists()) {
          await destination.delete();
        }
      }
    }
    throw lastError ?? StateError('下载安装包失败');
  }

  Future<String?> _fetchSha256WithFallback(String rawUrl) async {
    for (final prefix in downloadMirrorPrefixes) {
      final url = prefix.isEmpty ? rawUrl : '$prefix$rawUrl';
      try {
        final text = await _fetchText(
          Uri.parse(url),
          timeout: const Duration(seconds: 15),
        );
        return parseSha256Text(text);
      } catch (_) {
        // Try next mirror or skip if unavailable.
      }
    }
    return null;
  }

  Future<String> _fetchText(Uri uri, {required Duration timeout}) async {
    return _withNetworkRetry<String>((proxy) async {
      final client = _createHttpClient(timeout: timeout, proxy: proxy);
      try {
        final request = await client.getUrl(uri).timeout(timeout);
        request.headers.set(
          HttpHeaders.userAgentHeader,
          'Focus-Windows-Updater',
        );
        request.headers.set(
          HttpHeaders.acceptHeader,
          'application/vnd.github+json',
        );
        final response = await request.close().timeout(timeout);
        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw HttpException(
            '请求失败（HTTP ${response.statusCode}）',
            uri: uri,
          );
        }
        return await response.transform(utf8.decoder).join().timeout(timeout);
      } finally {
        client.close(force: true);
      }
    });
  }

  Future<void> _downloadFile(
    Uri uri,
    File destination, {
    void Function(int receivedBytes, int totalBytes)? onProgress,
  }) async {
    await _withNetworkRetry<void>((proxy) async {
      final client = _createHttpClient(
        timeout: const Duration(seconds: 20),
        proxy: proxy,
      );
      try {
        final request = await client
            .getUrl(uri)
            .timeout(const Duration(seconds: 20));
        request.headers.set(
          HttpHeaders.userAgentHeader,
          'Focus-Windows-Updater',
        );
        final response = await request.close().timeout(
          const Duration(seconds: 30),
        );
        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw HttpException(
            '下载失败（HTTP ${response.statusCode}）',
            uri: uri,
          );
        }

        final totalBytes = response.contentLength;
        var receivedBytes = 0;
        final sink = destination.openWrite();
        try {
          await for (final chunk in response) {
            sink.add(chunk);
            receivedBytes += chunk.length;
            onProgress?.call(receivedBytes, totalBytes);
          }
          await sink.flush();
        } finally {
          await sink.close();
        }
      } finally {
        client.close(force: true);
      }
    });
  }

  HttpClient _createHttpClient({
    required Duration timeout,
    String? proxy,
  }) {
    final client = HttpClient()..connectionTimeout = timeout;
    if (proxy != null && proxy.isNotEmpty) {
      client.findProxy = (_) => 'PROXY $proxy; DIRECT';
    }
    return client;
  }

  /// Tries enabled Windows system proxy (or env proxy) first, then direct
  /// connection, and finally falls back to a configured local ProxyServer if
  /// direct TLS handshake fails.
  Future<T> _withNetworkRetry<T>(Future<T> Function(String? proxy) action) async {
    final candidates = await _resolveProxyCandidates();
    Object? lastError;
    for (final proxy in candidates) {
      try {
        return await action(proxy);
      } catch (e) {
        lastError = e;
      }
    }
    throw lastError ?? StateError('网络请求失败');
  }

  Future<List<String?>> _resolveProxyCandidates() async {
    final candidates = <String?>[];
    void addUnique(String? value) {
      if (!candidates.contains(value)) {
        candidates.add(value);
      }
    }

    final envProxy =
        Platform.environment['HTTPS_PROXY'] ??
        Platform.environment['https_proxy'] ??
        Platform.environment['HTTP_PROXY'] ??
        Platform.environment['http_proxy'];
    if (envProxy != null && envProxy.trim().isNotEmpty) {
      addUnique(_normalizeProxyHostPort(envProxy));
    }

    final winProxy = await _readWindowsSystemProxy();
    if (winProxy.enabled && winProxy.server != null) {
      addUnique(winProxy.server);
    }

    // Direct connection attempt
    addUnique(null);

    // Fallback: if Windows has a configured ProxyServer (e.g. Clash on
    // 127.0.0.1:7897) even when system proxy toggle is off, try it when direct
    // TLS handshake fails.
    if (!winProxy.enabled && winProxy.server != null) {
      addUnique(winProxy.server);
    }

    return candidates;
  }

  static String? _normalizeProxyHostPort(String raw) {
    var value = raw.trim();
    if (value.isEmpty) return null;
    if (value.contains(';')) {
      for (final part in value.split(';')) {
        final trimmed = part.trim();
        if (trimmed.toLowerCase().startsWith('https=')) {
          value = trimmed.substring(6).trim();
          break;
        }
        if (trimmed.toLowerCase().startsWith('http=')) {
          value = trimmed.substring(5).trim();
        }
      }
    }
    value = value
        .replaceFirst(RegExp(r'^https?://', caseSensitive: false), '')
        .replaceAll(RegExp(r'/$'), '')
        .trim();
    return value.isEmpty ? null : value;
  }

  Future<({bool enabled, String? server})> _readWindowsSystemProxy() async {
    if (!Platform.isWindows) return (enabled: false, server: null);
    try {
      final result = await Process.run(
        'reg',
        const [
          'query',
          r'HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings',
        ],
      ).timeout(const Duration(seconds: 3));
      if (result.exitCode != 0) return (enabled: false, server: null);
      final output = result.stdout.toString();
      final enableMatch = RegExp(
        r'ProxyEnable\s+REG_DWORD\s+0x([0-9a-fA-F]+)',
      ).firstMatch(output);
      final enabled =
          enableMatch != null && int.tryParse(enableMatch.group(1)!, radix: 16) == 1;
      final serverMatch = RegExp(
        r'ProxyServer\s+REG_SZ\s+(.+)',
      ).firstMatch(output);
      final server = serverMatch != null
          ? _normalizeProxyHostPort(serverMatch.group(1)!)
          : null;
      return (enabled: enabled, server: server);
    } catch (_) {
      return (enabled: false, server: null);
    }
  }

  static Future<String> computeFileSha256(File file) async {
    final digest = await sha256.bind(file.openRead()).first;
    return digest.toString();
  }

  static String? parseSha256Text(String raw) {
    final match = RegExp(r'\b([a-fA-F0-9]{64})\b').firstMatch(raw);
    return match?.group(1)?.toLowerCase();
  }

  static WindowsUpdateRelease? pickLatestWindowsRelease(
    List<Map<String, dynamic>> releases,
  ) {
    WindowsUpdateRelease? best;
    for (final item in releases) {
      if (item['draft'] == true || item['prerelease'] == true) {
        continue;
      }
      final tagName = (item['tag_name'] as String?)?.trim() ?? '';
      final match = _windowsTagPattern.firstMatch(tagName);
      if (match == null) {
        continue;
      }
      final version = match.group(1)!;
      final assets = (item['assets'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();

      String? installerUrl;
      String? installerName;
      String? installerSha256Url;
      String? portableUrl;

      for (final asset in assets) {
        final name = (asset['name'] as String?)?.trim() ?? '';
        final lower = name.toLowerCase();
        final url = (asset['browser_download_url'] as String?)?.trim();
        if (url == null || url.isEmpty) continue;

        if (lower.endsWith('.exe')) {
          installerUrl = url;
          installerName = name;
        } else if (lower.endsWith('.exe.sha256')) {
          installerSha256Url = url;
        } else if (lower.endsWith('.zip') && lower.contains('windows')) {
          portableUrl = url;
        }
      }

      if (installerUrl == null && portableUrl == null) {
        continue;
      }

      final candidate = WindowsUpdateRelease(
        version: version,
        tagName: tagName,
        title: ((item['name'] as String?)?.trim().isNotEmpty ?? false)
            ? (item['name'] as String).trim()
            : 'Focus Windows v$version',
        notes: (item['body'] as String?)?.trim() ?? '',
        releasePageUrl: (item['html_url'] as String?)?.trim() ?? '',
        installerUrl: installerUrl,
        installerName: installerName,
        installerSha256Url: installerSha256Url,
        portableUrl: portableUrl,
        publishedAt: DateTime.tryParse(
          (item['published_at'] as String?) ?? '',
        ),
      );

      if (best == null || compareVersions(candidate.version, best.version) > 0) {
        best = candidate;
      }
    }
    return best;
  }

  static String normalizeVersion(String raw) {
    var v = raw.trim();
    if (v.startsWith('windows-')) {
      v = v.substring('windows-'.length);
    } else if (v.startsWith('v') || v.startsWith('V')) {
      v = v.substring(1);
    }
    final plusIndex = v.indexOf('+');
    if (plusIndex != -1) {
      v = v.substring(0, plusIndex);
    }
    final dashIndex = v.indexOf('-');
    if (dashIndex != -1) {
      v = v.substring(0, dashIndex);
    }
    return v;
  }

  static int compareVersions(String a, String b) {
    final partsA = normalizeVersion(a)
        .split('.')
        .map((e) => int.tryParse(e) ?? 0)
        .toList();
    final partsB = normalizeVersion(b)
        .split('.')
        .map((e) => int.tryParse(e) ?? 0)
        .toList();
    final maxLen = partsA.length > partsB.length
        ? partsA.length
        : partsB.length;
    for (var i = 0; i < maxLen; i++) {
      final va = i < partsA.length ? partsA[i] : 0;
      final vb = i < partsB.length ? partsB[i] : 0;
      if (va != vb) return va.compareTo(vb);
    }
    return 0;
  }
}
