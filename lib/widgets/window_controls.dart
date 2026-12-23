import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

class WindowControls extends StatefulWidget {
  final ColorScheme colorScheme;
  final double height;

  const WindowControls({
    super.key,
    required this.colorScheme,
    this.height = 52,
  });

  @override
  State<WindowControls> createState() => _WindowControlsState();
}

class _WindowControlsState extends State<WindowControls> with WindowListener {
  bool _isMaximized = false;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    _syncMaximizedState();
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  Future<void> _syncMaximizedState() async {
    try {
      final maximized = await windowManager.isMaximized();
      if (mounted && maximized != _isMaximized) {
        setState(() => _isMaximized = maximized);
      }
    } catch (_) {
      // Ignore in non-desktop or test environments without window_manager channel.
    }
  }

  @override
  void onWindowMaximize() {
    if (mounted && !_isMaximized) {
      setState(() => _isMaximized = true);
    }
  }

  @override
  void onWindowUnmaximize() {
    if (mounted && _isMaximized) {
      setState(() => _isMaximized = false);
    }
  }

  Future<void> _toggleMaximize() async {
    final isMaximized = await windowManager.isMaximized();
    if (isMaximized) {
      await windowManager.unmaximize();
    } else {
      await windowManager.maximize();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _WindowsCaptionButton(
          type: _WindowButtonType.minimize,
          height: widget.height,
          colorScheme: widget.colorScheme,
          tooltip: '最小化',
          onPressed: () => windowManager.minimize(),
        ),
        _WindowsCaptionButton(
          type: _isMaximized
              ? _WindowButtonType.restore
              : _WindowButtonType.maximize,
          height: widget.height,
          colorScheme: widget.colorScheme,
          tooltip: _isMaximized ? '向下还原' : '最大化',
          onPressed: _toggleMaximize,
        ),
        _WindowsCaptionButton(
          type: _WindowButtonType.close,
          height: widget.height,
          colorScheme: widget.colorScheme,
          tooltip: '关闭（最小化到托盘）',
          onPressed: () => windowManager.close(),
        ),
      ],
    );
  }
}

enum _WindowButtonType { minimize, maximize, restore, close }

class _WindowsCaptionButton extends StatefulWidget {
  final _WindowButtonType type;
  final double height;
  final ColorScheme colorScheme;
  final String tooltip;
  final VoidCallback onPressed;

  const _WindowsCaptionButton({
    required this.type,
    required this.height,
    required this.colorScheme,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  State<_WindowsCaptionButton> createState() => _WindowsCaptionButtonState();
}

class _WindowsCaptionButtonState extends State<_WindowsCaptionButton> {
  bool _hovered = false;
  bool _pressed = false;

  bool get _isClose => widget.type == _WindowButtonType.close;

  Color get _backgroundColor {
    final isDark = widget.colorScheme.brightness == Brightness.dark;
    if (_isClose) {
      if (_pressed) return const Color(0xFFC42B1C).withValues(alpha: 0.9);
      if (_hovered) return const Color(0xFFE81123);
      return Colors.transparent;
    }
    if (_pressed) {
      return widget.colorScheme.onSurface.withValues(alpha: isDark ? 0.14 : 0.12);
    }
    if (_hovered) {
      return widget.colorScheme.onSurface.withValues(alpha: isDark ? 0.10 : 0.07);
    }
    return Colors.transparent;
  }

  Color get _iconColor {
    if (_isClose && (_hovered || _pressed)) {
      return Colors.white;
    }
    final isDark = widget.colorScheme.brightness == Brightness.dark;
    return widget.colorScheme.onSurface.withValues(
      alpha: _hovered ? (isDark ? 0.95 : 0.92) : (isDark ? 0.78 : 0.72),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.tooltip,
      waitDuration: const Duration(milliseconds: 500),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() {
          _hovered = false;
          _pressed = false;
        }),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: widget.onPressed,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 100),
            width: 46,
            height: widget.height,
            color: _backgroundColor,
            child: Center(
              child: CustomPaint(
                size: const Size(11, 11),
                painter: _WindowCaptionIconPainter(
                  type: widget.type,
                  color: _iconColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WindowCaptionIconPainter extends CustomPainter {
  final _WindowButtonType type;
  final Color color;

  const _WindowCaptionIconPainter({
    required this.type,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (type) {
      case _WindowButtonType.minimize:
        final y = size.height / 2;
        canvas.drawLine(Offset(0.5, y), Offset(size.width - 0.5, y), paint);
        break;
      case _WindowButtonType.maximize:
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(0.75, 0.75, size.width - 1.5, size.height - 1.5),
          const Radius.circular(1.5),
        );
        canvas.drawRRect(rect, paint);
        break;
      case _WindowButtonType.restore:
        final frontRect = RRect.fromRectAndRadius(
          Rect.fromLTWH(0.75, 2.75, size.width - 3.5, size.height - 3.5),
          const Radius.circular(1.2),
        );
        canvas.drawRRect(frontRect, paint);

        final backPath = Path()
          ..moveTo(2.75, 2.75)
          ..lineTo(2.75, 1.5)
          ..quadraticBezierTo(2.75, 0.75, 3.5, 0.75)
          ..lineTo(size.width - 1.5, 0.75)
          ..quadraticBezierTo(
            size.width - 0.75,
            0.75,
            size.width - 0.75,
            1.5,
          )
          ..lineTo(size.width - 0.75, size.height - 3.5)
          ..quadraticBezierTo(
            size.width - 0.75,
            size.height - 2.75,
            size.width - 1.5,
            size.height - 2.75,
          )
          ..lineTo(size.width - 2.75, size.height - 2.75);
        canvas.drawPath(backPath, paint);
        break;
      case _WindowButtonType.close:
        const inset = 1.0;
        canvas.drawLine(
          const Offset(inset, inset),
          Offset(size.width - inset, size.height - inset),
          paint,
        );
        canvas.drawLine(
          Offset(size.width - inset, inset),
          Offset(inset, size.height - inset),
          paint,
        );
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _WindowCaptionIconPainter oldDelegate) {
    return oldDelegate.type != type || oldDelegate.color != color;
  }
}
