import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:safar_cash/core/components/lottie.dart';
import 'package:safar_cash/core/extensions/context_extension.dart';

class GlassDialog extends StatelessWidget {
  const GlassDialog({
    super.key,
    required this.child,
    required this.accent,
    this.padding,
  });

  final Widget child;
  final Color accent;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final surface = scheme.surface;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      backgroundColor: Colors.transparent,
      shadowColor: Colors.transparent,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          boxShadow: [
            BoxShadow(
              color: scheme.shadow.withValues(alpha: 0.12),
              blurRadius: 28,
              offset: const Offset(0, 18),
            ),
          ],
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                surface,
                Color.lerp(surface, scheme.surfaceContainerHighest, 0.4)!,
              ],
            ),
            border: Border.all(
              color: accent.withValues(alpha: 0.18),
              width: 1.1,
            ),
          ),
          child: Padding(
            padding: padding ?? const EdgeInsets.fromLTRB(26, 28, 26, 24),
            child: child,
          ),
        ),
      ),
    );
  }
}

class DialogProgressContent extends StatelessWidget {
  const DialogProgressContent({
    super.key,
    required this.title,
    required this.status,
    required this.progress,
    required this.accent,
    this.lottieAsset,
  });

  final String title;
  final String status;
  final double progress;
  final Color accent;
  final String? lottieAsset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final showDeterminate = progress > 0 && progress <= 1;
    final percent = (progress.clamp(0.0, 1.0) * 100).toInt();
    final onSurface = theme.colorScheme.onSurface;
    final muted = onSurface.withValues(alpha: 0.7);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Align(
          alignment: Alignment.center,
          child: Text(
            title,
            style: textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: onSurface,
            ),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 20),
        if (lottieAsset != null)
          SizedBox(
            height: 180,
            width: 180,
            child: Lottie.asset(
              lottieAsset!,
              decoder: customDecoder,
              repeat: true,
              fit: BoxFit.contain,
            ),
          )
        else
          SizedBox(
            height: 72,
            width: 72,
            child: CircularProgressIndicator(
              value: showDeterminate ? progress.clamp(0.0, 1.0) : null,
              strokeWidth: 5,
              color: accent,
              strokeCap: StrokeCap.round,
            ),
          ),
        const SizedBox(height: 20),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: Text(
            status,
            key: ValueKey(status),
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(color: muted),
          ),
        ),
        const SizedBox(height: 20),
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: LinearProgressIndicator(
            minHeight: 10,
            backgroundColor: theme.colorScheme.surfaceContainerHighest
                .withValues(alpha: 0.7),
            valueColor: AlwaysStoppedAnimation<Color>(accent),
            value: showDeterminate ? progress.clamp(0.0, 1.0) : null,
          ),
        ),
        if (showDeterminate) ...[
          const SizedBox(height: 12),
          Text(
            '$percent%',
            style: textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: accent,
            ),
          ),
        ],
      ],
    );
  }
}

enum DialogMessageType { info, success, warning, error }

class DialogMessageContent extends StatelessWidget {
  const DialogMessageContent({
    super.key,
    required this.title,
    required this.message,
    required this.type,
    required this.onPrimaryTap,
    required this.primaryLabel,
    this.onSecondaryTap,
    this.secondaryLabel,
  });

  final String title;
  final String message;
  final DialogMessageType type;
  final VoidCallback onPrimaryTap;
  final String primaryLabel;
  final VoidCallback? onSecondaryTap;
  final String? secondaryLabel;

  IconData get _icon {
    switch (type) {
      case DialogMessageType.success:
        return Icons.check_circle_rounded;
      case DialogMessageType.warning:
        return Icons.warning_amber_rounded;
      case DialogMessageType.error:
        return Icons.error_rounded;
      case DialogMessageType.info:
        return Icons.info_rounded;
    }
  }

  Color _accent(ColorScheme scheme) {
    switch (type) {
      case DialogMessageType.success:
        return const Color(0xFF00C48C);
      case DialogMessageType.warning:
        return const Color(0xFFFFB020);
      case DialogMessageType.error:
        return scheme.error;
      case DialogMessageType.info:
        return scheme.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = context.textStyle;
    final accent = _accent(scheme);
    final onSurface = scheme.onSurface;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildBadge(accent),
        const SizedBox(height: 18),
        Text(
          title,
          textAlign: TextAlign.center,
          style: textTheme.titleMedium.copyWith(
            fontWeight: FontWeight.w700,
            color: onSurface,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          message,
          textAlign: TextAlign.center,
          style: textTheme.bodyMedium.copyWith(
            color: onSurface.withValues(alpha: 0.74),
          ),
        ),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            if (secondaryLabel != null && onSecondaryTap != null) ...[
              TextButton(
                onPressed: onSecondaryTap,
                child: Text(
                  secondaryLabel!,
                  style: textTheme.labelLarge.copyWith(color: onSurface),
                ),
              ),
              const SizedBox(width: 8),
            ],
            FilledButton(
              onPressed: onPrimaryTap,
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.white,
              ),
              child: Text(
                primaryLabel,
                style: textTheme.labelLarge.copyWith(color: Colors.white),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildBadge(Color accent) {
    return Container(
      height: 72,
      width: 72,
      padding: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: accent.withValues(alpha: 0.14),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.18),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Icon(_icon, color: accent, size: 50),
    );
  }
}
