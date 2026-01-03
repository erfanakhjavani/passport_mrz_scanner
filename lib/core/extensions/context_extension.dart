import 'package:flutter/material.dart';

import '../styles/app_text_style.dart';

extension ContextExtension on BuildContext {
  AppTypography get textStyle => AppTextStyles.fromContext(this);
}
