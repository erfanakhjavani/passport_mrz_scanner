import 'dart:io';

import 'package:camera/camera.dart' as cam;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:lottie/lottie.dart';
import 'package:safar_cash/core/components/buttons.dart';
import 'package:safar_cash/core/components/lottie.dart';
import 'package:safar_cash/core/gen/assets.gen.dart';
import 'package:safar_cash/core/extensions/context_extension.dart';
import 'package:safar_cash/features/auth/passport_verify/controllers/passport_verification_controller.dart';
import 'package:safar_cash/features/auth/passport_verify/utils/guide_geometry.dart';
import 'package:permission_handler/permission_handler.dart';

class PassportCameraSection extends GetView<PassportVerificationController> {
  const PassportCameraSection({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (controller.isProcessing.value &&
          controller.capturedFile.value != null) {
        return PassportProcessingOverlay(
          file: File(controller.capturedFile.value!.path),
          align: controller.processingAlignment,
          scale: controller.processingScaleAnimation,
          rotation: controller.processingRotationAnimation,
          arrived: controller.processingArrived.value,
        );
      }

      if (controller.capturedFile.value != null) {
        return const SizedBox.shrink();
      }

      final pendingFile = controller.pendingImageFile.value;
      if (pendingFile != null) {
        final heroTag = pendingFile.path;
        return Center(
          child: Hero(
            tag: heroTag,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Image.file(pendingFile, fit: BoxFit.cover),
              ),
            ),
          ),
        );
      }

      if (!controller.hasPermissions.value) {
        return _PermissionRequestOverlay(controller: controller);
      }

      if (controller.isBusy.value && !controller.isInitialized.value) {
        final cs = Theme.of(context).colorScheme;
        return Container(
          color: cs.surfaceContainerHighest.withValues(alpha: 0.06),
          alignment: Alignment.center,
          child: const ButtonLoading(size: 72),
        );
      }

      final camController = controller.cameraController;
      if (!controller.isInitialized.value || camController == null) {
        final theme = Theme.of(context);
        final cs = theme.colorScheme;
        final errorMessage = controller.cameraError.value;
        final waitingText =
            errorMessage ??
            (controller.isSuspendedForPicker.value
                ? 'Opening gallery...'
                : 'Starting camera...');
        final showRetry = !controller.isBusy.value;
        final showSettingsAction =
            controller.isCameraPermanentlyDenied ||
            controller.isGalleryPermanentlyDenied;

        return Container(
          color: cs.surfaceContainerHighest.withValues(alpha: 0.04),
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.photo_camera_front_outlined,
                    size: 48,
                    color: cs.onSurface.withValues(alpha: 0.5),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    waitingText,
                    style: context.textStyle.bodyLarge,
                    textAlign: TextAlign.center,
                  ),
                  if (errorMessage != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'You can retry the camera to capture a clear passport photo.',
                      style: context.textStyle.bodyMedium.copyWith(
                        color: cs.onSurface.withValues(alpha: 0.65),
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  const SizedBox(height: 16),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      if (showRetry)
                        GradientButton(
                          text: 'Retry camera',
                          icon: Icons.refresh_rounded,
                          height: 48,
                          maxWidth: 200,
                          enabled: !controller.isBusy.value,
                          isLoading: controller.isBusy.value,
                          onTap: controller.isBusy.value
                              ? null
                              : () => controller.initializeCamera(),
                        ),
                      if (showSettingsAction)
                        OutlinedButton.icon(
                          onPressed: () => openAppSettings(),
                          icon: const Icon(Icons.settings_outlined),
                          label: const Text('Open settings'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      }

      return LayoutBuilder(
        builder: (context, constraints) {
          controller.setPreviewSize(constraints.biggest);
          return const Stack(
            fit: StackFit.expand,
            children: [
              _CameraPreviewLayer(),
              Positioned.fill(
                child: IgnorePointer(child: PassportGuideOverlay()),
              ),
            ],
          );
        },
      );
    });
  }
}

class _PermissionRequestOverlay extends StatelessWidget {
  final PassportVerificationController controller;
  const _PermissionRequestOverlay({required this.controller});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final theme = Theme.of(context);
      final cs = theme.colorScheme;
      final guidance =
          controller.permissionGuidance.value ??
          'Please grant camera and photo access to continue.';
      final busy = controller.permissionRequesting.value;
      final showSettings =
          controller.isCameraPermanentlyDenied ||
          controller.isGalleryPermanentlyDenied;

      return Container(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.08),
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_outline, size: 48, color: cs.primary),
                const SizedBox(height: 12),
                Text(
                  'Permissions required',
                  style: context.textStyle.titleMedium.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  guidance,
                  style: context.textStyle.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    icon: busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.verified_user_outlined),
                    label: Text(busy ? 'Requesting…' : 'Allow access'),
                    onPressed: busy
                        ? null
                        : () => controller.requestPermissions(),
                  ),
                ),
                if (showSettings) ...[
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => openAppSettings(),
                    child: const Text('Open Settings'),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    });
  }
}

class _CameraPreviewLayer extends GetView<PassportVerificationController> {
  const _CameraPreviewLayer();

  @override
  Widget build(BuildContext context) {
    final camController = controller.cameraController;
    if (camController == null) {
      return const SizedBox.shrink();
    }
    return RepaintBoundary(child: cam.CameraPreview(camController));
  }
}

class PassportGuideOverlay extends StatelessWidget {
  const PassportGuideOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        return CustomPaint(
          painter: PassportGuidePainter(
            primary: cs.primary,
            secondary: cs.secondary,
            dimColor: Colors.black.withValues(alpha: 0.35),
          ),
          isComplex: true,
          willChange: false,
        );
      },
    );
  }
}

class PassportGuidePainter extends CustomPainter {
  final Color primary;
  final Color secondary;
  final Color dimColor;

  PassportGuidePainter({
    required this.primary,
    required this.secondary,
    required this.dimColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final guideRRect = GuideGeometry.guideRRect(size);
    final guideRect = guideRRect.outerRect;

    final dimPath = Path.combine(
      PathOperation.difference,
      Path()..addRect(Offset.zero & size),
      Path()..addRRect(guideRRect),
    );
    canvas.drawPath(dimPath, Paint()..color = dimColor);

    canvas.drawRRect(
      guideRRect,
      Paint()..color = Colors.white.withValues(alpha: 0.08),
    );

    final grad = SweepGradient(
      colors: [
        primary.withValues(alpha: .95),
        secondary.withValues(alpha: .95),
        primary.withValues(alpha: .95),
      ],
      stops: const [0, .5, 1],
    );
    canvas.drawRRect(
      guideRRect,
      Paint()
        ..shader = grad.createShader(guideRect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );

    final guideW = guideRect.width;
    final guideH = guideRect.height;
    final left = guideRect.left;
    final top = guideRect.top;

    final photoW = guideW * 0.20;
    final photoH = guideH * 0.30;
    final photoRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(left + guideW * 0.09, top + guideH * 0.32, photoW, photoH),
      const Radius.circular(10),
    );
    canvas.drawRRect(
      photoRect,
      Paint()
        ..color = Colors.white.withValues(alpha: .25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    final chipW = guideW * 0.16;
    final chipH = guideH * 0.10;
    final chipRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(left + guideW * 0.72, top + guideH * 0.12, chipW, chipH),
      const Radius.circular(8),
    );
    canvas.drawRRect(
      chipRect,
      Paint()
        ..color = Colors.white.withValues(alpha: .22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    final mrzLeft = left + guideW * 0.06;
    final mrzRight = left + guideW * 0.94;
    final mrzY1 = top + guideH * 0.80;
    final mrzY2 = top + guideH * 0.87;
    final mrzPaint = Paint()
      ..color = Colors.white.withValues(alpha: .55)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(mrzLeft, mrzY1), Offset(mrzRight, mrzY1), mrzPaint);
    canvas.drawLine(Offset(mrzLeft, mrzY2), Offset(mrzRight, mrzY2), mrzPaint);

    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: .28)
      ..strokeWidth = 2;
    final baseY = top + guideH * 0.38;
    for (int i = 0; i < 4; i++) {
      final y = baseY + i * (guideH * 0.055);
      canvas.drawLine(
        Offset(left + guideW * 0.58, y),
        Offset(left + guideW * 0.92, y),
        linePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant PassportGuidePainter oldDelegate) {
    return oldDelegate.primary != primary ||
        oldDelegate.secondary != secondary ||
        oldDelegate.dimColor != dimColor;
  }
}

class PassportProcessingOverlay extends StatelessWidget {
  final File file;
  final Animation<Alignment> align;
  final Animation<double> scale;
  final Animation<double> rotation;
  final bool arrived;

  const PassportProcessingOverlay({
    super.key,
    required this.file,
    required this.align,
    required this.scale,
    required this.rotation,
    required this.arrived,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(color: cs.surface.withValues(alpha: 0.55)),
        Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 48.0),
            child: Text(
              'Please wait a moment, we are verifying…',
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              textAlign: TextAlign.center,
            ),
          ),
        ),
        AnimatedBuilder(
          animation: Listenable.merge([align, scale, rotation]),
          builder: (context, _) {
            return Align(
              alignment: align.value,
              child: Transform.scale(
                scale: scale.value,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.file(file, width: 220, fit: BoxFit.cover),
                ),
              ),
            );
          },
        ),
        if (arrived)
          Lottie.asset(Assets.lottie.scanner, decoder: customDecoder),
      ],
    );
  }
}
