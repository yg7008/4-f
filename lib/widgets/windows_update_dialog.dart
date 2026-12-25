import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../providers/windows_update_provider.dart';
import 'app_dialog.dart';

Future<void> showWindowsUpdateDialog(BuildContext context) {
  return showAppDialog<void>(
    context: context,
    builder: (context) => const _WindowsUpdateDialog(),
  );
}

class _WindowsUpdateDialog extends ConsumerWidget {
  const _WindowsUpdateDialog();

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    const mb = 1024 * 1024;
    if (bytes >= mb) {
      return '${(bytes / mb).toStringAsFixed(1)} MB';
    }
    return '${(bytes / 1024).toStringAsFixed(0)} KB';
  }

  Future<void> _openReleasePage(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final updateState = ref.watch(windowsUpdateProvider);
    final notifier = ref.read(windowsUpdateProvider.notifier);
    final release = updateState.release;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isWorking =
        updateState.status == WindowsUpdateStatus.downloading ||
        updateState.status == WindowsUpdateStatus.verifying ||
        updateState.status == WindowsUpdateStatus.installing;

    if (release == null) {
      return AppDialogContainer(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '检查更新',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                updateState.errorMessage ??
                    '当前已是最新版本（v${updateState.currentVersion}）。',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 18),
              AppDialogButton(
                label: '知道了',
                isPrimary: true,
                onTap: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      );
    }

    final progress = updateState.downloadProgress;
    String statusText = '';
    if (updateState.status == WindowsUpdateStatus.downloading) {
      if (updateState.totalBytes > 0) {
        final pct = ((progress ?? 0) * 100).toStringAsFixed(0);
        statusText =
            '正在下载安装包... $pct%（${_formatBytes(updateState.receivedBytes)} / ${_formatBytes(updateState.totalBytes)}）';
      } else {
        statusText =
            '正在下载安装包... ${_formatBytes(updateState.receivedBytes)}';
      }
    } else if (updateState.status == WindowsUpdateStatus.verifying) {
      statusText = '下载完成，正在校验 SHA-256 完整性...';
    } else if (updateState.status == WindowsUpdateStatus.installing) {
      statusText = '正在启动静默安装，应用将自动重启...';
    }

    return PopScope(
      canPop: !isWorking,
      child: AppDialogContainer(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: cs.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.system_update_alt_rounded,
                      color: cs.primary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '发现新版本 v${release.version}',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '当前版本 v${updateState.currentVersion} → 最新版本 v${release.version}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxHeight: 220),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cs.surface.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: cs.outlineVariant.withValues(alpha: 0.4),
                  ),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    release.notes.isNotEmpty
                        ? release.notes
                        : '本次发布包含桌面端体验优化与稳定性修复。',
                    style: theme.textTheme.bodySmall?.copyWith(
                      height: 1.55,
                      color: cs.onSurface.withValues(alpha: 0.88),
                    ),
                  ),
                ),
              ),
              if (isWorking) ...[
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: updateState.status == WindowsUpdateStatus.downloading
                        ? progress
                        : null,
                    minHeight: 8,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  statusText,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
              if (updateState.status == WindowsUpdateStatus.error &&
                  updateState.errorMessage != null) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: cs.errorContainer.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    updateState.errorMessage!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: cs.onErrorContainer,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              if (!isWorking) ...[
                Row(
                  children: [
                    if (release.canOneClickInstall)
                      Expanded(
                        flex: 3,
                        child: AppDialogButton(
                          label: updateState.status == WindowsUpdateStatus.error
                              ? '重试自动更新'
                              : '立即更新',
                          isPrimary: true,
                          onTap: () => notifier.startUpdate(),
                        ),
                      )
                    else
                      Expanded(
                        flex: 3,
                        child: AppDialogButton(
                          label: '前往下载',
                          isPrimary: true,
                          onTap: () => _openReleasePage(
                            release.releasePageUrl.isNotEmpty
                                ? release.releasePageUrl
                                : notifier.releasesPageUrl,
                          ),
                        ),
                      ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: AppDialogButton(
                        label: '稍后提醒',
                        onTap: () {
                          notifier.dismissBanner();
                          Navigator.of(context).pop();
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: () async {
                        await notifier.ignoreCurrentRelease();
                        if (context.mounted) Navigator.of(context).pop();
                      },
                      child: Text(
                        '忽略此版本',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => _openReleasePage(
                        release.releasePageUrl.isNotEmpty
                            ? release.releasePageUrl
                            : notifier.releasesPageUrl,
                      ),
                      child: Text(
                        '浏览器手动下载',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: cs.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
