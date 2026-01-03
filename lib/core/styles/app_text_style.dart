import 'package:flutter/material.dart';

class AppTextStyles {
  static AppTypography fromContext(BuildContext context) {
    final locale = Localizations.localeOf(context);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final languageCode = locale.languageCode.toLowerCase();
    final fontFamily = _fontFamilyForLanguage(languageCode);
    final isRtl = languageCode == 'ar' || languageCode == 'fa';
    final baseColor = isDark ? Colors.white : Colors.black;

    return isDark
        ? AppTypography.dark(
            fontFamily: fontFamily,
            color: baseColor,
            isRtl: isRtl,
          )
        : AppTypography.light(
            fontFamily: fontFamily,
            color: baseColor,
            isRtl: isRtl,
          );
  }

  static String _fontFamilyForLanguage(String code) {
    switch (code) {
      case 'ar':
        return 'Cairo';
      case 'fa':
        return 'Vazirmatn';
      default:
        return 'Poppins';
    }
  }
}

class AppTypography {
  final TextStyle headlineLarge;
  final TextStyle headlineMedium;
  final TextStyle headlineSmall;
  final TextStyle titleLarge;
  final TextStyle titleMedium;
  final TextStyle titleSmall;
  final TextStyle bodyLarge;
  final TextStyle bodyMedium;
  final TextStyle bodySmall;
  final TextStyle labelLarge;
  final TextStyle labelMedium;
  final TextStyle labelSmall;

  AppTypography._({
    required this.headlineLarge,
    required this.headlineMedium,
    required this.headlineSmall,
    required this.titleLarge,
    required this.titleMedium,
    required this.titleSmall,
    required this.bodyLarge,
    required this.bodyMedium,
    required this.bodySmall,
    required this.labelLarge,
    required this.labelMedium,
    required this.labelSmall,
  });

  factory AppTypography.light({
    required String fontFamily,
    required Color color,
    bool isRtl = false,
  }) {
    final base = TextStyle(fontFamily: fontFamily, color: color);
    return AppTypography._(
      headlineLarge: base.copyWith(fontSize: 32, fontWeight: FontWeight.bold),
      headlineMedium: base.copyWith(fontSize: 24, fontWeight: FontWeight.w600),
      headlineSmall: base.copyWith(fontSize: 20, fontWeight: FontWeight.w600),
      titleLarge: base.copyWith(fontSize: 18, fontWeight: FontWeight.w500),
      titleMedium: base.copyWith(fontSize: 16, fontWeight: FontWeight.w500),
      titleSmall: base.copyWith(fontSize: 14, fontWeight: FontWeight.w400),
      bodyLarge: base.copyWith(fontSize: 16),
      bodyMedium: base.copyWith(fontSize: 14),
      bodySmall: base.copyWith(fontSize: isRtl ? 15 : 12),
      labelLarge: base.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
      labelMedium: base.copyWith(fontSize: 12, fontWeight: FontWeight.w500),
      labelSmall: base.copyWith(fontSize: 10, fontWeight: FontWeight.w400),
    );
  }

  factory AppTypography.dark({
    required String fontFamily,
    required Color color,
    bool isRtl = false,
  }) {
    final base = TextStyle(fontFamily: fontFamily, color: color);
    return AppTypography._(
      headlineLarge: base.copyWith(fontSize: 32, fontWeight: FontWeight.bold),
      headlineMedium: base.copyWith(fontSize: 24, fontWeight: FontWeight.w600),
      headlineSmall: base.copyWith(fontSize: 20, fontWeight: FontWeight.w600),
      titleLarge: base.copyWith(fontSize: 18, fontWeight: FontWeight.w500),
      titleMedium: base.copyWith(fontSize: 16, fontWeight: FontWeight.w500),
      titleSmall: base.copyWith(fontSize: 14, fontWeight: FontWeight.w400),
      bodyLarge: base.copyWith(fontSize: 16),
      bodyMedium: base.copyWith(fontSize: 14),
      bodySmall: base.copyWith(fontSize: isRtl ? 15 : 12),
      labelLarge: base.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
      labelMedium: base.copyWith(fontSize: 12, fontWeight: FontWeight.w500),
      labelSmall: base.copyWith(fontSize: 10, fontWeight: FontWeight.w400),
    );
  }
}
