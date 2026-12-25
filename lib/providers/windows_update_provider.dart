import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/windows_update_service.dart';

enum WindowsUpdateStatus {
  idle,
  checking,
  upToDate,
  available,
  downloading,
  verifying,
  installing,
  error,
}

class WindowsUpdateState {
  final WindowsUpdateStatus status;
  final String currentVersion;
  final WindowsUpdateRelease? release;
  final int receivedBytes;
  final int totalBytes;
  final String? errorMessage;
  final String? ignoredVersion;
  final bool bannerDismissed;

  const WindowsUpdateState({
    this.status = WindowsUpdateStatus.idle,
    this.currentVersion = '',
    this.release,
    this.receivedBytes = 0,
    this.totalBytes = -1,
    this.errorMessage,
    this.ignoredVersion,
    this.bannerDismissed = false,
  });

  bool get isBusy =>
      status == WindowsUpdateStatus.checking ||
      status == WindowsUpdateStatus.downloading ||
      status == WindowsUpdateStatus.verifying ||
      status == WindowsUpdateStatus.installing;

  bool get hasAvailableUpdate => release != null &&
      (status == WindowsUpdateStatus.available ||
          status == WindowsUpdateStatus.downloading ||
          status == WindowsUpdateStatus.verifying ||
          status == WindowsUpdateStatus.installing ||
          (status == WindowsUpdateStatus.error && release != null));

  bool get shouldShowBadge {
    if (release == null || bannerDismissed) return false;
    if (ignoredVersion != null &&
        WindowsUpdateService.compareVersions(
              release!.version,
              ignoredVersion!,
            ) <=
            0) {
      return false;
    }
    return hasAvailableUpdate;
  }

  double? get downloadProgress {
    if (totalBytes <= 0) return null;
    return (receivedBytes / totalBytes).clamp(0.0, 1.0);
  }

  WindowsUpdateState copyWith({
    WindowsUpdateStatus? status,
    String? currentVersion,
    WindowsUpdateRelease? release,
    bool clearRelease = false,
    int? receivedBytes,
    int? totalBytes,
    String? errorMessage,
    bool clearError = false,
    String? ignoredVersion,
    bool? bannerDismissed,
  }) {
    return WindowsUpdateState(
      status: status ?? this.status,
      currentVersion: currentVersion ?? this.currentVersion,
      release: clearRelease ? null : (release ?? this.release),
      receivedBytes: receivedBytes ?? this.receivedBytes,
      totalBytes: totalBytes ?? this.totalBytes,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      ignoredVersion: ignoredVersion ?? this.ignoredVersion,
      bannerDismissed: bannerDismissed ?? this.bannerDismissed,
    );
  }
}

class WindowsUpdateNotifier extends StateNotifier<WindowsUpdateState> {
  WindowsUpdateNotifier(this._service) : super(const WindowsUpdateState());

  final WindowsUpdateService _service;

  String get releasesPageUrl => _service.releasesPageUrl;

  Future<void> checkForUpdates({bool silent = false}) async {
    if (kIsWeb || !Platform.isWindows) return;
    if (state.isBusy) return;

    final ignored = await _service.getIgnoredVersion();
    final currentVersion = await _service.getCurrentVersion();
    state = state.copyWith(
      status: WindowsUpdateStatus.checking,
      currentVersion: currentVersion,
      ignoredVersion: ignored,
      clearError: true,
    );

    try {
      final result = await _service.checkForUpdate(
        currentVersionOverride: currentVersion,
      );
      if (result.hasUpdate && result.latestRelease != null) {
        state = state.copyWith(
          status: WindowsUpdateStatus.available,
          currentVersion: result.currentVersion,
          release: result.latestRelease,
          bannerDismissed: silent ? state.bannerDismissed : false,
          clearError: true,
        );
      } else {
        state = state.copyWith(
          status: WindowsUpdateStatus.upToDate,
          currentVersion: result.currentVersion,
          clearRelease: true,
          clearError: true,
        );
      }
    } catch (e) {
      if (silent) {
        state = state.copyWith(
          status: WindowsUpdateStatus.idle,
          clearError: true,
        );
      } else {
        state = state.copyWith(
          status: WindowsUpdateStatus.error,
          errorMessage: _friendlyError(e),
        );
      }
    }
  }

  Future<void> startUpdate() async {
    final release = state.release;
    if (release == null || state.isBusy) return;

    state = state.copyWith(
      status: WindowsUpdateStatus.downloading,
      receivedBytes: 0,
      totalBytes: -1,
      clearError: true,
    );

    try {
      await _service.downloadAndInstall(
        release,
        onProgress: (received, total) {
          state = state.copyWith(
            status: WindowsUpdateStatus.downloading,
            receivedBytes: received,
            totalBytes: total,
          );
        },
        onVerifying: () {
          state = state.copyWith(status: WindowsUpdateStatus.verifying);
        },
        onLaunchingInstaller: () {
          state = state.copyWith(status: WindowsUpdateStatus.installing);
        },
      );
    } catch (e) {
      state = state.copyWith(
        status: WindowsUpdateStatus.error,
        errorMessage: _friendlyError(e),
      );
    }
  }

  Future<void> ignoreCurrentRelease() async {
    final release = state.release;
    if (release == null) return;
    await _service.setIgnoredVersion(release.version);
    state = state.copyWith(
      ignoredVersion: release.version,
      bannerDismissed: true,
    );
  }

  void dismissBanner() {
    state = state.copyWith(bannerDismissed: true);
  }

  String _friendlyError(Object error) {
    final msg = error.toString();
    if (msg.contains('HandshakeException')) {
      return '连接 GitHub TLS 握手失败（可能受网络环境影响），请稍后重试或检查代理设置。';
    }
    if (msg.contains('SocketException') || msg.contains('TimeoutException')) {
      return '网络连接 GitHub 失败，请检查网络后重试，或直接打开浏览器下载。';
    }
    return msg
        .replaceFirst('Bad state: ', '')
        .replaceFirst('HttpException: ', '');
  }
}

final windowsUpdateServiceProvider = Provider<WindowsUpdateService>((ref) {
  return WindowsUpdateService();
});

final windowsUpdateProvider =
    StateNotifierProvider<WindowsUpdateNotifier, WindowsUpdateState>((ref) {
      return WindowsUpdateNotifier(ref.watch(windowsUpdateServiceProvider));
    });
