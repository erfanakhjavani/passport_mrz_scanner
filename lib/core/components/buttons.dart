import 'package:flutter/material.dart';
import 'package:safar_cash/core/extensions/context_extension.dart';

import '../enums/enums.dart';
import '../styles/colors.dart';

class GradientButton extends StatefulWidget {
  const GradientButton({
    super.key,
    required this.text,
    required this.enabled,
    this.onTap,
    this.isLoading = false,
    this.icon,
    this.iconSize = 20,
    this.iconSpacing = 8,
    this.height = 56,
    this.minWidth = 160,
    this.maxWidth,
    this.expand = true,
  });

  final String text;
  final bool enabled;
  final VoidCallback? onTap;
  final bool isLoading;
  final IconData? icon;
  final double iconSize;
  final double iconSpacing;
  final double height;
  final double minWidth;
  final double? maxWidth;
  final bool expand;

  @override
  State<GradientButton> createState() => _GradientButtonState();
}

class _GradientButtonState extends State<GradientButton>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Animation<double>? _pulse;

  AnimationController _ensureController() {
    var controller = _controller;
    if (controller != null) return controller;
    controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _controller = controller;
    _pulse = Tween<double>(
      begin: 0.98,
      end: 1.02,
    ).animate(CurvedAnimation(parent: controller, curve: Curves.easeInOut));
    return controller;
  }

  @override
  void initState() {
    super.initState();
    if (widget.isLoading) {
      _ensureController().repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant GradientButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    final controller = _controller;
    if (widget.isLoading) {
      if (controller == null) {
        _ensureController().repeat(reverse: true);
      } else if (!controller.isAnimating) {
        controller.repeat(reverse: true);
      }
    } else {
      controller?.stop();
      controller?.reset();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Animation<double> scaleAnimation;
    if (widget.isLoading) {
      final controller = _ensureController();
      if (!controller.isAnimating) {
        controller.repeat(reverse: true);
      }
      scaleAnimation = _pulse ?? const AlwaysStoppedAnimation<double>(1.0);
    } else {
      scaleAnimation = const AlwaysStoppedAnimation<double>(1.0);
    }

    Widget buttonSurface = AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      height: widget.height,
      constraints: BoxConstraints(
        minHeight: widget.height,
        minWidth: widget.expand ? widget.minWidth : 0,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: widget.enabled
              ? const [MyColors.originalOrange, Color(0xFFFF8A00)]
              : const [Color(0xFF64748B), Color(0xFF334155)],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: widget.enabled
            ? [
                BoxShadow(
                  color: const Color(0xFFFF8A00).withValues(alpha: 0.30),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
              ]
            : const [],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: widget.enabled ? widget.onTap : null,
          child: Center(
            child: widget.icon == null
                ? Text(
                    widget.text,
                    style: context.textStyle.bodyLarge.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        widget.icon,
                        size: widget.iconSize,
                        color: Colors.white,
                      ),
                      SizedBox(width: widget.iconSpacing),
                      Flexible(
                        child: Text(
                          widget.text,
                          style: context.textStyle.bodyLarge.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );

    if (widget.expand) {
      buttonSurface = SizedBox(width: double.infinity, child: buttonSurface);
    }

    if (widget.maxWidth != null) {
      buttonSurface = ConstrainedBox(
        constraints: BoxConstraints(maxWidth: widget.maxWidth!),
        child: buttonSurface,
      );
    }

    return ScaleTransition(
      scale: scaleAnimation,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 250),
        opacity: widget.enabled ? 1 : 0.6,
        child: buttonSurface,
      ),
    );
  }
}

// Circular gradient-border button for camera controls
class CircleBorderButton extends StatefulWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final int? rotation; // in quarter turns
  final CircleBtnStyle style;
  const CircleBorderButton({
    super.key,
    required this.icon,
    this.onTap,
    this.rotation,
    this.tooltip,
    this.style = CircleBtnStyle.border,
  });

  @override
  State<CircleBorderButton> createState() => _CircleBorderButtonState();
}

class _CircleBorderButtonState extends State<CircleBorderButton> {
  bool _pressed = false;
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final enabled = widget.onTap != null;

    final showBorder = widget.style == CircleBtnStyle.border;

    final inner = Center(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: widget.style == CircleBtnStyle.whiteFill
              ? Colors.white
              : (widget.style == CircleBtnStyle.border
                    ? Colors.white.withValues(
                        alpha: enabled ? (_hover ? 0.25 : 0.20) : 0.14,
                      )
                    : null),
          gradient: widget.style == CircleBtnStyle.gradientFill
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [cs.primary, cs.secondary],
                )
              : null,
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
          child: Icon(
            widget.icon,
            key: ValueKey(widget.icon),
            size: 24,
            color: widget.style == CircleBtnStyle.gradientFill
                ? Colors.white
                : widget.style == CircleBtnStyle.whiteFill
                ? Colors.black
                : Theme.of(context).textTheme.labelLarge?.color?.withValues(
                    alpha: enabled ? 0.95 : 0.5,
                  ),
          ),
        ),
      ),
    );

    Widget core = AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      width: 64,
      height: 64,
      transform: Matrix4.translationValues(0.0, _pressed ? 1.5 : 0.0, 0.0),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            blurRadius: 16,
            offset: const Offset(0, 8),
            color: cs.primary.withValues(alpha: _pressed ? 0.12 : 0.18),
          ),
        ],
      ),
      child: showBorder
          ? CustomPaint(
              painter: _GradientCircleBorderPainter(
                cs.primary,
                cs.secondary,
                enabled ? 1.0 : 0.4,
              ),
              child: inner,
            )
          : inner,
    );

    core = GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
      onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
      onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
      onTap: widget.onTap,
      child: core,
    );

    core = MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: core,
    );

    if ((widget.tooltip ?? '').isNotEmpty) {
      core = Tooltip(message: widget.tooltip!, child: core);
    }

    return RotatedBox(quarterTurns: widget.rotation ?? 0, child: core);
  }
}

class _GradientCircleBorderPainter extends CustomPainter {
  final Color a;
  final Color b;
  final double opacity;
  _GradientCircleBorderPainter(this.a, this.b, this.opacity);

  @override
  void paint(Canvas c, Size s) {
    final rOuter = s.width / 2;
    final rInner = rOuter - 4; // 4px border

    final rect = Rect.fromCircle(
      center: Offset(rOuter, rOuter),
      radius: rOuter,
    );
    final sweep = SweepGradient(
      colors: [
        a.withValues(alpha: opacity),
        b.withValues(alpha: opacity),
        a.withValues(alpha: opacity),
      ],
      stops: const [0.0, 0.5, 1.0],
    );
    final p = Paint()
      ..shader = sweep.createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;

    c.drawCircle(Offset(rOuter, rOuter), rInner, p);
  }

  @override
  bool shouldRepaint(covariant _GradientCircleBorderPainter old) =>
      a != old.a || b != old.b || opacity != old.opacity;
}
