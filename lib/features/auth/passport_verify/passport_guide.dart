import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:lottie/lottie.dart';
import 'package:safar_cash/core/components/buttons.dart';
import 'package:safar_cash/core/components/lottie.dart';
import 'package:safar_cash/core/extensions/context_extension.dart';

import '../../../core/gen/assets.gen.dart';

/// Intro screen shown one step before the camera page
class PassportIntroPage extends StatelessWidget {
  final VoidCallback? onContinue;
  const PassportIntroPage({super.key, this.onContinue});

  @override
  Widget build(BuildContext context) {
    return Material(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: SingleChildScrollView(
              child: Column(
                children: [
                  // Title
                  Text(
                    'Passport verification',
                    style: context.textStyle.titleLarge.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "Please capture only the passport's biographical information page.",
                    style: context.textStyle.bodyMedium,
                  ),
                  const SizedBox(height: 16),

                  // Lottie slot (placeholder)
                  const AspectRatio(aspectRatio: 16 / 9, child: _LottieSlot()),
                  const SizedBox(height: 16),

                  // Tips / Instructions
                  const _InstructionTile(
                    icon: Icons.wb_sunny_outlined,
                    text: 'Use enough light, avoid shadows',
                  ),
                  8.verticalSpace,
                  const _InstructionTile(
                    icon: Icons.wifi,
                    text: 'Ensure a stable internet connection',
                  ),
                  8.verticalSpace,
                  const _InstructionTile(
                    icon: Icons.crop_free_rounded,
                    text: 'Keep your passport aligned within the guide frame',
                  ),
                  8.verticalSpace,
                  const _InstructionTile(
                    icon: Icons.motion_photos_off_outlined,
                    text: 'Avoid flash and reflections on the info page',
                  ),
                  8.verticalSpace,
                  const _InstructionTile(
                    icon: Icons.badge_outlined,
                    text: 'Capture only the biographical info page (Bio page)',
                  ),

                  24.verticalSpace,
                  // Continue button
                  GradientButton(
                    enabled: true,
                    onTap: onContinue ?? () {},
                    text: 'Continue',
                    maxWidth: 220,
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

/// Instruction row with icon + text
class _InstructionTile extends StatelessWidget {
  final IconData icon;
  final String text;
  const _InstructionTile({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: SweepGradient(
              colors: [cs.primary, cs.secondary, cs.primary],
              stops: const [0.0, 0.5, 1.0],
            ),
          ),
          child: Icon(icon, size: 16, color: Colors.white),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: context.textStyle.bodyMedium)),
      ],
    );
  }
}

/// Placeholder slot for Lottie; swap with your Lottie.asset(...) later
class _LottieSlot extends StatelessWidget {
  const _LottieSlot();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerHigh.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outline.withValues(alpha: 0.25)),
      ),
      alignment: Alignment.center,
      child: Lottie.asset(
        Assets.lottie.mRZPassportScan,
        decoder: customDecoder,
        repeat: false,
        height: 150,
      ),
    );
  }
}
