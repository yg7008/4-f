import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:hotkey_manager/hotkey_manager.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';

import 'desktop_event_bus.dart';

class WindowsShellService with TrayListener, WindowListener {
  WindowsShellService._();
  static final WindowsShellService instance = WindowsShellService._();

  bool _initialized = false;
  final HotKey _openPaletteHotKey = HotKey(
    key: PhysicalKeyboardKey.keyK,
    modifiers: [HotKeyModifier.control],
    scope: HotKeyScope.system,
  );

  Future<void> initialize() async {
    if (_initialized || kIsWeb || !Platform.isWindows) return;

    try {
      trayManager.addListener(this);
      windowManager.addListener(this);

      try {
        await trayManager.setIcon('assets/images/tray_icon.ico');
      } catch (_) {
        // Fallback for systems that fail to render ICO tray assets.
        await trayManager.setIcon('assets/images/512x512_logo.png');
      }
      await trayManager.setToolTip('四象限 · Focus');
      await trayManager.setContextMenu(
        Menu(
          items: [
            MenuItem(key: 'show', label: '显示主窗口'),
            MenuItem.separator(),
            MenuItem(key: 'quick_add', label: '快速新建任务'),
            MenuItem(key: 'command_palette', label: '打开命令面板'),
            MenuItem.separator(),
            MenuItem(key: 'quit', label: '退出'),
          ],
        ),
      );

      await hotKeyManager.register(
        _openPaletteHotKey,
        keyDownHandler: (_) async {
          if (await windowManager.isMinimized()) {
            await windowManager.restore();
          }
          await windowManager.show();
          await windowManager.focus();
          DesktopEventBus.instance.emit(
            DesktopShellEventType.openCommandPalette,
          );
        },
      );
    } catch (e, s) {
      if (kDebugMode) {
        debugPrint('WindowsShellService initialize failed: $e');
        debugPrint('$s');
      }
    }

    _initialized = true;
  }

  Future<void> dispose() async {
    if (!_initialized) return;
    await hotKeyManager.unregister(_openPaletteHotKey);
    await trayManager.destroy();
    trayManager.removeListener(this);
    windowManager.removeListener(this);
    _initialized = false;
  }

  @override
  void onTrayMenuItemClick(MenuItem menuItem) {
    switch (menuItem.key) {
      case 'show':
        DesktopEventBus.instance.emit(DesktopShellEventType.showWindow);
        break;
      case 'quick_add':
        DesktopEventBus.instance.emit(DesktopShellEventType.quickAddTask);
        break;
      case 'command_palette':
        DesktopEventBus.instance.emit(DesktopShellEventType.openCommandPalette);
        break;
      case 'quit':
        _quitApp();
        break;
    }
  }

  Future<void> _quitApp() async {
    try {
      await dispose();
    } catch (_) {}
    await windowManager.setPreventClose(false);
    await windowManager.destroy();
  }

  @override
  void onTrayIconMouseDown() {
    DesktopEventBus.instance.emit(DesktopShellEventType.showWindow);
  }

  @override
  void onTrayIconRightMouseDown() {
    trayManager.popUpContextMenu();
  }

  @override
  Future<void> onWindowClose() async {
    if (!Platform.isWindows) return;
    final isPreventClose = await windowManager.isPreventClose();
    if (isPreventClose) {
      await windowManager.hide();
    }
  }
}
