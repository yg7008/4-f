import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../providers/app_icon_badge_provider.dart';
import '../providers/overdue_popup_provider.dart';
import '../providers/show_completed_provider.dart';
import '../providers/task_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/windows_update_provider.dart';
import '../services/notification_service.dart';
import 'app_dialog.dart';
import 'windows_update_dialog.dart';

const Color _macDanger = Color(0xFFFF4D57);

bool _isDarkScheme(ColorScheme cs) => cs.brightness == Brightness.dark;

Color _ink(ColorScheme cs, {double dark = 0.55, double light = 0.72}) {
  return cs.onSurface.withValues(alpha: _isDarkScheme(cs) ? dark : light);
}

Color _panel(ColorScheme cs, {double dark = 0.72, double light = 0.90}) {
  return cs.surface.withValues(alpha: _isDarkScheme(cs) ? dark : light);
}

void showDesktopSettingsFlyout(
  BuildContext context,
  GlobalKey anchorKey, {
  VoidCallback? onToggleFocusMode,
  VoidCallback? onOpenShortcuts,
}) {
  final RenderBox renderBox =
      anchorKey.currentContext!.findRenderObject() as RenderBox;
  final Offset offset = renderBox.localToGlobal(Offset.zero);
  final Size size = renderBox.size;

  showDialog(
    context: context,
    barrierDismissible: true,
    barrierColor: Colors.transparent,
    builder: (context) => Stack(
      children: [
        Positioned(
          top: offset.dy + size.height + 8,
          right: MediaQuery.of(context).size.width - offset.dx - size.width,
          child: _DesktopSettingsFlyout(
            onToggleFocusMode: onToggleFocusMode,
            onOpenShortcuts: onOpenShortcuts,
          ),
        ),
      ],
    ),
  );
}

class _DesktopSettingsFlyout extends ConsumerStatefulWidget {
  final VoidCallback? onToggleFocusMode;
  final VoidCallback? onOpenShortcuts;

  const _DesktopSettingsFlyout({
    this.onToggleFocusMode,
    this.onOpenShortcuts,
  });

  @override
  ConsumerState<_DesktopSettingsFlyout> createState() =>
      _DesktopSettingsFlyoutState();
}

class _DesktopSettingsFlyoutState extends ConsumerState<_DesktopSettingsFlyout>
    with SingleTickerProviderStateMixin {
  bool _showAbout = false;
  late AnimationController _animController;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;
  String _version = '';

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      duration: const Duration(milliseconds: 220),
      vsync: this,
    );
    _fadeAnim = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOut));
    _slideAnim = Tween<Offset>(
      begin: const Offset(0.04, 0),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOut));
    _animController.forward();
    _loadVersion();
  }

  Future<void> _loadVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (mounted) setState(() => _version = info.version);
    } catch (_) {
      if (mounted) setState(() => _version = '2.1.0');
    }
  }

  void _navigateTo(bool about) {
    _animController.reverse().then((_) {
      if (mounted) {
        setState(() => _showAbout = about);
        _animController.forward();
      }
    });
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final accent = colorScheme.primary;

    return Material(
      color: Colors.transparent,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            width: 300,
            decoration: BoxDecoration(
              color: _panel(colorScheme),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: _ink(colorScheme, dark: 0.10, light: 0.18),
                width: 0.5,
              ),
            ),
            padding: const EdgeInsets.all(16),
            child: FadeTransition(
              opacity: _fadeAnim,
              child: SlideTransition(
                position: _slideAnim,
                child: _showAbout
                    ? _buildAboutPanel(theme, colorScheme)
                    : _buildMainPanel(theme, colorScheme, accent),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _macToggle({
    required bool value,
    required ValueChanged<bool> onChanged,
    required Color accent,
  }) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 58,
        height: 30,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          color: value
              ? accent.withValues(alpha: 0.24)
              : _ink(Theme.of(context).colorScheme, dark: 0.08, light: 0.14),
          border: Border.all(
            color: value
                ? accent.withValues(alpha: 0.38)
                : _ink(Theme.of(context).colorScheme, dark: 0.14, light: 0.24),
            width: 0.5,
          ),
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 180),
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          curve: Curves.easeOutCubic,
          child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.25),
                  blurRadius: 6,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  BoxDecoration _glassTile(
    ColorScheme colorScheme, {
    bool selected = false,
    Color? accent,
  }) {
    final highlight = accent ?? colorScheme.primary;
    return BoxDecoration(
      color: selected
          ? _ink(colorScheme, dark: 0.08, light: 0.12)
          : _ink(colorScheme, dark: 0.05, light: 0.08),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
        color: selected
            ? highlight.withValues(alpha: 0.40)
            : _ink(colorScheme, dark: 0.10, light: 0.18),
        width: 0.5,
      ),
    );
  }

  Widget _buildMainPanel(ThemeData theme, ColorScheme colorScheme, Color accent) {
    final appTheme = ref.watch(themeProvider);
    final showCompletedAsync = ref.watch(showCompletedTasksProvider);
    final showCompleted = showCompletedAsync.value ?? false;
    final appIconBadgeEnabledAsync = ref.watch(appIconBadgeProvider);
    final appIconBadgeEnabled = appIconBadgeEnabledAsync.value ?? true;
    final overduePopupEnabledAsync = ref.watch(overduePopupProvider);
    final overduePopupEnabled = overduePopupEnabledAsync.value ?? true;
    final allTasks = ref.watch(taskProvider);
    final completedCount = allTasks.where((t) => t.isCompleted).length;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: _themeButton(
                icon: Icons.nights_stay_rounded,
                label: '深色',
                selected: appTheme == AppTheme.dark,
                onTap: () {
                  ref.read(themeProvider.notifier).setTheme(AppTheme.dark);
                  HapticFeedback.selectionClick();
                },
                colorScheme: colorScheme,
                theme: theme,
                accent: accent,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _themeButton(
                icon: Icons.wb_sunny_rounded,
                label: '浅色',
                selected: appTheme == AppTheme.light,
                onTap: () {
                  ref.read(themeProvider.notifier).setTheme(AppTheme.light);
                  HapticFeedback.selectionClick();
                },
                colorScheme: colorScheme,
                theme: theme,
                accent: accent,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _themeButton(
                icon: Icons.brightness_3_rounded,
                label: '纯黑',
                selected: appTheme == AppTheme.amoled,
                onTap: () {
                  ref.read(themeProvider.notifier).setTheme(AppTheme.amoled);
                  HapticFeedback.selectionClick();
                },
                colorScheme: colorScheme,
                theme: theme,
                accent: accent,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: _themeButton(
            icon: Icons.info_outline_rounded,
            label: '关于',
            selected: false,
            onTap: () => _navigateTo(true),
            colorScheme: colorScheme,
            theme: theme,
            accent: accent,
          ),
        ),
        const SizedBox(height: 10),
        _showCompletedRow(showCompleted, theme, colorScheme, accent),
        const SizedBox(height: 10),
        _overduePopupRow(overduePopupEnabled, theme, colorScheme, accent),
        const SizedBox(height: 10),
        _appIconBadgeRow(appIconBadgeEnabled, theme, colorScheme, accent),
        const SizedBox(height: 10),
        _clearCompletedRow(completedCount, theme, colorScheme),
      ],
    );
  }

  Widget _themeButton({
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
    required ColorScheme colorScheme,
    required ThemeData theme,
    required Color accent,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: _glassTile(
          colorScheme,
          selected: selected,
          accent: accent,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 20,
              color: selected
                  ? accent
                  : _ink(colorScheme, dark: 0.55, light: 0.75),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: selected
                    ? accent
                    : _ink(colorScheme, dark: 0.55, light: 0.75),
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                fontSize: 12.5,
              ),
            ),
            const SizedBox(height: 4),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                color: selected ? accent : Colors.transparent,
                shape: BoxShape.circle,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _showCompletedRow(
    bool showCompleted,
    ThemeData theme,
    ColorScheme colorScheme,
    Color accent,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: _glassTile(colorScheme),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '显示已完成',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: _ink(colorScheme, dark: 0.92, light: 0.92),
                    fontSize: 14.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '在界面中显示已完成任务',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: _ink(colorScheme, dark: 0.45, light: 0.62),
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          _macToggle(
            value: showCompleted,
            accent: accent,
            onChanged: (_) {
              ref.read(showCompletedTasksProvider.notifier).toggle();
              HapticFeedback.lightImpact();
            },
          ),
        ],
      ),
    );
  }

  Widget _clearCompletedRow(
    int completedCount,
    ThemeData theme,
    ColorScheme colorScheme,
  ) {
    final hasCompleted = completedCount > 0;
    return GestureDetector(
      onTap: hasCompleted ? () => _handleClear(completedCount) : null,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: hasCompleted ? 1.0 : 0.4,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: _glassTile(
            colorScheme,
            selected: hasCompleted,
            accent: _macDanger,
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: _macDanger.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.delete_sweep_rounded,
                  color: _macDanger,
                  size: 16,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '清理已完成',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: _ink(colorScheme, dark: 0.92, light: 0.92),
                        fontSize: 14.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hasCompleted
                          ? '共 $completedCount 条已完成任务'
                          : '暂无可清理任务',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: _ink(colorScheme, dark: 0.45, light: 0.62),
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: _ink(colorScheme, dark: 0.40, light: 0.62),
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _overduePopupRow(
    bool overduePopupEnabled,
    ThemeData theme,
    ColorScheme colorScheme,
    Color accent,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: _glassTile(colorScheme),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '逾期桌面弹窗提醒',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: _ink(colorScheme, dark: 0.92, light: 0.92),
                        fontSize: 14.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '任务逾期时弹出系统通知并置顶提醒',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: _ink(colorScheme, dark: 0.45, light: 0.62),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _macToggle(
                value: overduePopupEnabled,
                accent: accent,
                onChanged: (value) {
                  ref.read(overduePopupProvider.notifier).setEnabled(value);
                  HapticFeedback.lightImpact();
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(vertical: 8),
                side: BorderSide(
                  color: accent.withValues(alpha: 0.35),
                  width: 0.8,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () async {
                HapticFeedback.selectionClick();
                try {
                  await NotificationService().showNow(
                    id: 900099,
                    title: '四象限 · 桌面提醒测试',
                    body: '桌面通知正常！任务逾期时将自动弹窗并播放提示音。',
                    urgent: true,
                    includeTaskActions: false,
                  );
                } catch (_) {}
              },
              icon: Icon(
                Icons.notifications_active_outlined,
                size: 15,
                color: accent,
              ),
              label: Text(
                '测试桌面通知',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: accent,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _appIconBadgeRow(
    bool appIconBadgeEnabled,
    ThemeData theme,
    ColorScheme colorScheme,
    Color accent,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: _glassTile(colorScheme),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '应用图标角标',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: _ink(colorScheme, dark: 0.92, light: 0.92),
                    fontSize: 14.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '显示到期任务数量',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: _ink(colorScheme, dark: 0.45, light: 0.62),
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          _macToggle(
            value: appIconBadgeEnabled,
            accent: accent,
            onChanged: (value) {
              ref.read(appIconBadgeProvider.notifier).setEnabled(value);
              HapticFeedback.lightImpact();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildAboutPanel(ThemeData theme, ColorScheme colorScheme) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            GestureDetector(
              onTap: () => _navigateTo(false),
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: _ink(colorScheme, dark: 0.06, light: 0.10),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _ink(colorScheme, dark: 0.10, light: 0.18),
                    width: 0.5,
                  ),
                ),
                child: Icon(
                  Icons.arrow_back_rounded,
                  size: 16,
                  color: _ink(colorScheme, dark: 0.75, light: 0.85),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              '关于 四象限',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: _ink(colorScheme, dark: 0.92, light: 0.92),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: _glassTile(colorScheme),
          child: Column(
            children: [
              Text(
                _version.isNotEmpty ? '版本 $_version' : '版本 2.2.8',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: _ink(colorScheme, dark: 0.45, light: 0.62),
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '专注当下，用四象限清晰规划每一天。',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: _ink(colorScheme, dark: 0.92, light: 0.92),
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                '所有数据仅保存在本地设备',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: _ink(colorScheme, dark: 0.45, light: 0.62),
                  fontSize: 12.5,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        if (!kIsWeb && Platform.isWindows) ...[
          const SizedBox(height: 12),
          _buildWindowsUpdateTile(theme, colorScheme),
        ],
      ],
    );
  }

  Widget _buildWindowsUpdateTile(ThemeData theme, ColorScheme colorScheme) {
    final updateState = ref.watch(windowsUpdateProvider);
    final notifier = ref.read(windowsUpdateProvider.notifier);
    final hasUpdate =
        updateState.hasAvailableUpdate && updateState.release != null;
    final isChecking = updateState.status == WindowsUpdateStatus.checking;

    String title = '检查更新';
    String subtitle = '从 GitHub Releases 检查 Windows 新版本';
    if (isChecking) {
      title = '正在检查更新...';
      subtitle = '正在连接 GitHub Releases';
    } else if (hasUpdate) {
      title = '发现新版本 v${updateState.release!.version}';
      subtitle = '点击查看更新日志并一键更新';
    } else if (updateState.status == WindowsUpdateStatus.upToDate) {
      title = '已是最新版本';
      subtitle = '当前版本 v${updateState.currentVersion}，点击重新检查';
    } else if (updateState.status == WindowsUpdateStatus.error) {
      title = '检查更新失败';
      subtitle = updateState.errorMessage ?? '请检查网络后重试';
    }

    return GestureDetector(
      onTap: isChecking
          ? null
          : () async {
              final navigator = Navigator.of(context);
              final rootContext = Navigator.of(
                context,
                rootNavigator: true,
              ).context;
              if (hasUpdate) {
                navigator.pop();
                showWindowsUpdateDialog(rootContext);
                return;
              }
              await notifier.checkForUpdates(silent: false);
              if (!mounted) return;
              final next = ref.read(windowsUpdateProvider);
              if (next.hasAvailableUpdate &&
                  next.release != null &&
                  rootContext.mounted) {
                navigator.pop();
                showWindowsUpdateDialog(rootContext);
              }
            },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: _glassTile(colorScheme).copyWith(
          border: Border.all(
            color: hasUpdate
                ? colorScheme.primary.withValues(alpha: 0.45)
                : _ink(colorScheme, dark: 0.10, light: 0.18),
            width: hasUpdate ? 1 : 0.5,
          ),
        ),
        child: Row(
          children: [
            if (isChecking)
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: colorScheme.primary,
                ),
              )
            else
              Icon(
                hasUpdate
                    ? Icons.system_update_alt_rounded
                    : Icons.refresh_rounded,
                size: 18,
                color: hasUpdate
                    ? colorScheme.primary
                    : _ink(colorScheme, dark: 0.72, light: 0.80),
              ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: hasUpdate
                          ? colorScheme.primary
                          : _ink(colorScheme, dark: 0.92, light: 0.92),
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: _ink(colorScheme, dark: 0.45, light: 0.62),
                      fontSize: 11.5,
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

  Future<void> _handleClear(int count) async {
    Navigator.pop(context);
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (context) => AppDialogContainer(
        child: Builder(
          builder: (context) {
        final colorScheme = Theme.of(context).colorScheme;
        final theme = Theme.of(context);
        return ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
            '清理已完成任务？',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
              const SizedBox(height: 10),
              Text(
                '将永久删除 $count 条已完成任务。',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: AppDialogButton(
                      label: '取消',
                      onTap: () => Navigator.pop(context, false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppDialogButton(
                      label: '确认清理',
                      isDestructive: true,
                      onTap: () => Navigator.pop(context, true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
          },
        ),
      ),
    );

    if (confirmed == true) {
      await ref.read(taskProvider.notifier).clearCompletedTasks();
      ref.read(showCompletedTasksProvider.notifier).set(false);
    }
  }
}
