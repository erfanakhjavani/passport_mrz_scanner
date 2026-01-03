import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:safar_cash/core/components/buttons.dart';
import 'package:safar_cash/core/extensions/context_extension.dart';
import 'package:safar_cash/features/auth/passport_verify/controllers/passport_verification_controller.dart';
import 'package:safar_cash/features/auth/passport_verify/widgets/passport_camera_section.dart';

class PassportVerificationPage extends GetView<PassportVerificationController> {
  final VoidCallback? onVerified;
  const PassportVerificationPage({super.key, this.onVerified});

  @override
  Widget build(BuildContext context) {
    controller.registerOnVerified(onVerified);
    final viewportHeight = MediaQuery.of(context).size.height;

    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Passport verification',
                      style: context.textStyle.titleLarge.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Please capture only the passport\'s biographical information page.',
                      style: context.textStyle.bodyMedium,
                    ),
                    const SizedBox(height: 12),
                    Obx(() {
                      final isBusy = controller.isBusy.value;
                      final cs = Theme.of(context).colorScheme;
                      return Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: cs.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: cs.primary.withValues(alpha: 0.18),
                            width: 1.2,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.info_outline,
                                  size: 20,
                                  color: cs.primary,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'Passport scanner needs a clear photo. If the camera has trouble, simply upload an existing passport photo from your gallery.',
                                    style: context.textStyle.bodyMedium,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Center(
                              child: GradientButton(
                                text: 'Choose from gallery',
                                enabled: !isBusy,
                                isLoading: isBusy,
                                icon: Icons.photo_library_outlined,
                                height: 48,
                                minWidth: 0,
                                maxWidth: 300,
                                expand: false,
                                onTap: isBusy
                                    ? null
                                    : () => controller.pickFromGallery(),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                    const SizedBox(height: 8),
                    RepaintBoundary(
                      child: SizedBox(
                        height: viewportHeight * 0.6,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: const PassportCameraSection(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
