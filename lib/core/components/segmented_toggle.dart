import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

class SegmentedToggleOption {
  const SegmentedToggleOption({required this.label, this.icon});

  final String label;
  final IconData? icon;
}

class SegmentedToggle extends StatelessWidget {
  const SegmentedToggle({
    super.key,
    required this.leftOption,
    required this.rightOption,
    required this.isRightSelected,
    required this.onChanged,
    this.height = 44,
    this.backgroundColor,
    this.borderColor,
    this.activeColor,
    this.inactiveForegroundColor,
    this.activeForegroundColor,
  });

  final SegmentedToggleOption leftOption;
  final SegmentedToggleOption rightOption;
  final bool isRightSelected;
  final ValueChanged<bool> onChanged;
  final double height;
  final Color? backgroundColor;
  final Color? borderColor;
  final Color? activeColor;
  final Color? inactiveForegroundColor;
  final Color? activeForegroundColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool isDark = scheme.brightness == Brightness.dark;
    final Color baseActive = activeColor ?? scheme.primary;
    final Color baseInactive =
        inactiveForegroundColor ?? scheme.onSurface.withValues(alpha: 0.7);
    final Color activeFg =
        activeForegroundColor ?? (isDark ? scheme.onPrimary : baseActive);
    final Color bgColor = backgroundColor ?? scheme.surfaceContainerHigh;
    final Color borderCol =
        borderColor ??
        (isDark
            ? scheme.outlineVariant.withValues(alpha: 0.7)
            : scheme.outlineVariant.withValues(alpha: 0.4));

    return Container(
      height: height,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderCol),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.12)
                : Colors.black.withValues(alpha: 0.04),
            blurRadius: isDark ? 12 : 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          _buildSegment(
            context,
            option: leftOption,
            selected: !isRightSelected,
            onTap: () => onChanged(false),
            activeColor: baseActive,
            activeForeground: activeFg,
            inactiveForeground: baseInactive,
          ),
          _buildSegment(
            context,
            option: rightOption,
            selected: isRightSelected,
            onTap: () => onChanged(true),
            activeColor: baseActive,
            activeForeground: activeFg,
            inactiveForeground: baseInactive,
          ),
        ],
      ),
    );
  }

  Widget _buildSegment(
    BuildContext context, {
    required SegmentedToggleOption option,
    required bool selected,
    required VoidCallback onTap,
    required Color activeColor,
    required Color activeForeground,
    required Color inactiveForeground,
  }) {
    final isDark = Theme.of(context).colorScheme.brightness == Brightness.dark;
    final Color activeBg = activeColor.withValues(alpha: isDark ? 0.18 : 0.12);

    final textStyle =
        Theme.of(context).textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w600,
          color: selected ? activeForeground : inactiveForeground,
        ) ??
        TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: selected ? activeForeground : inactiveForeground,
        );

    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? activeBg : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (option.icon != null) ...[
                Icon(
                  option.icon,
                  size: 18,
                  color: selected ? activeForeground : inactiveForeground,
                ),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  option.label,
                  style: textStyle,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SexSegmentedControl extends StatelessWidget {
  const SexSegmentedControl({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final String value; // expected values: 'M' or 'F'
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isFemale = value.toUpperCase() == 'F';
    const maleAccent = Color(0xFF2563EB);
    const femaleAccent = Color(0xFFEC4899);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: scheme.surfaceContainerHigh,
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.18),
        ),
      ),
      child: Row(
        children: [
          _SexPill(
            label: 'Male',
            code: 'M',
            icon: FontAwesomeIcons.person,
            accent: maleAccent,
            active: !isFemale,
            textTheme: textTheme,
            scheme: scheme,
            onTap: () => onChanged('M'),
          ),
          _SexPill(
            label: 'Female',
            code: 'F',
            icon: FontAwesomeIcons.personDress,
            accent: femaleAccent,
            active: isFemale,
            textTheme: textTheme,
            scheme: scheme,
            onTap: () => onChanged('F'),
          ),
        ],
      ),
    );
  }
}

class _SexPill extends StatelessWidget {
  const _SexPill({
    required this.label,
    required this.code,
    required this.icon,
    required this.accent,
    required this.active,
    required this.textTheme,
    required this.scheme,
    required this.onTap,
  });

  final String label;
  final String code;
  final IconData icon;
  final Color accent;
  final bool active;
  final TextTheme textTheme;
  final ColorScheme scheme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: active ? accent.withValues(alpha: 0.12) : Colors.transparent,
          border: Border.all(
            color: active
                ? accent.withValues(alpha: 0.45)
                : scheme.outlineVariant.withValues(alpha: 0.24),
            width: active ? 1.2 : 1.0,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 16,
                    color: active
                        ? accent
                        : scheme.onSurface.withValues(alpha: 0.55),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: active
                          ? accent
                          : scheme.onSurface.withValues(alpha: 0.8),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    code,
                    style: textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: active
                          ? accent.withValues(alpha: 0.7)
                          : scheme.onSurface.withValues(alpha: 0.5),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
