import 'dart:ui';

class GuideGeometry {
  static const double margin = 15.0;
  static const double aspect = 16 / 9; // matches original guide proportions
  static const double radius = 16.0;

  static Rect guideRect(Size size) {
    final maxW = size.width - margin * 2;
    final maxH = size.height - margin * 2;

    double guideW = maxW;
    double guideH = guideW / aspect;
    if (guideH > maxH) {
      guideH = maxH;
      guideW = guideH * aspect;
    }

    final left = (size.width - guideW) / 2;
    final top = (size.height - guideH) / 2;
    return Rect.fromLTWH(left, top, guideW, guideH);
  }

  static RRect guideRRect(Size size) {
    return RRect.fromRectAndRadius(
      guideRect(size),
      const Radius.circular(radius),
    );
  }
}
