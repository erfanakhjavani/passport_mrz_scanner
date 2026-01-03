import 'dart:io';

import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:get/get.dart';
import 'package:safar_cash/core/extensions/context_extension.dart';
import 'package:safar_cash/features/auth/passport_verify/controllers/passport_verification_controller.dart';
import 'package:safar_cash/features/auth/passport_verify/models/mrz_parser.dart';
import 'package:safar_cash/features/auth/phone_auth/domain/phone_country.dart'
    as phone;

class PassportInfoPage extends StatefulWidget {
  const PassportInfoPage({super.key, this.onConfirmed, this.onRetake});

  final VoidCallback? onConfirmed;
  final VoidCallback? onRetake;

  @override
  State<PassportInfoPage> createState() => _PassportInfoPageState();
}

String _countryNameFromMrz(String code) {
  if (code.isEmpty) return code;
  final upper = code.toUpperCase();
  for (final country in phone.passportCountries) {
    final passportCode = country.passportCode;
    if (passportCode != null && passportCode.toUpperCase() == upper) {
      return country.name;
    }
  }
  return code;
}

class _PassportInfoPageState extends State<PassportInfoPage>
    with SingleTickerProviderStateMixin {
  late final PassportVerificationController _passportController =
      Get.find<PassportVerificationController>();
  late final AnimationController _animationController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  );
  late final Animation<double> _opacity = CurvedAnimation(
    parent: _animationController,
    curve: Curves.easeOutCubic,
  );
  late final Animation<Offset> _slide =
      Tween<Offset>(begin: const Offset(0, 0.04), end: Offset.zero).animate(
        CurvedAnimation(
          parent: _animationController,
          curve: Curves.easeOutCubic,
        ),
      );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _animationController.forward();
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _handleConfirm(MrzResult result) async {
    final success = await _passportController.confirmMrzDetails(result);
    if (success) {
      widget.onConfirmed?.call();
    }
  }

  void _onFormSubmit(MrzResult result) {
    _handleConfirm(result);
  }

  Future<void> _handleRetake() async {
    await _passportController.cancelSelection();
    widget.onRetake?.call();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Obx(() {
          final result = _passportController.pendingMrzResult.value;
          final imageFile = _passportController.pendingImageFile.value;
          if (result == null) {
            return _EmptyPassportInfo(onRetake: _handleRetake);
          }
          return FadeTransition(
            opacity: _opacity,
            child: SlideTransition(
              position: _slide,
              child: Stack(
                children: [
                  const _PassportInfoBackground(),
                  SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                    child: Column(
                      crossAxisAlignment: .stretch,
                      children: [
                        PassportPreviewCard(
                          imageFile: imageFile,
                          result: result,
                          onRetake: _handleRetake,
                        ),
                        // ValiditySummary(validity: result.validity,
                        //   expiryPolicyOk: result.hasMinimumExpiry,
                        // ),
                        const SizedBox(height: 24),
                        ReviewFormShell(
                          child: MrzReviewForm(
                            key: ValueKey(result.raw),
                            result: result,
                            countries: phone.passportCountries,
                            onSubmit: _onFormSubmit,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _EmptyPassportInfo extends StatelessWidget {
  const _EmptyPassportInfo({required this.onRetake});

  final Future<void> Function() onRetake;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
      child: Column(
        mainAxisAlignment: .center,
        children: [
          Icon(Icons.info_outline, size: 64, color: theme.colorScheme.primary),
          const SizedBox(height: 16),
          Text(
            'No passport data available',
            style: context.textStyle.titleMedium.copyWith(
              fontWeight: FontWeight.w700,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'Please go back and capture or select your passport photo again.',
            style: context.textStyle.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () => onRetake(),
            child: const Text('Try again'),
          ),
        ],
      ),
    );
  }
}

class PassportPreviewCard extends StatelessWidget {
  const PassportPreviewCard({
    super.key,
    required this.imageFile,
    required this.result,
    required this.onRetake,
  });

  final File? imageFile;
  final MrzResult result;
  final VoidCallback onRetake;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final heroTag = imageFile?.path;

    final preview = AspectRatio(
      aspectRatio: 3 / 2,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: LinearGradient(
            colors: [
              theme.colorScheme.primary.withValues(alpha: 0.2),
              theme.colorScheme.secondary.withValues(alpha: 0.18),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: theme.colorScheme.primary.withValues(alpha: 0.08),
              blurRadius: 26,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (imageFile != null)
              Image.file(imageFile!, fit: BoxFit.cover)
            else
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      theme.colorScheme.primary.withValues(alpha: 0.32),
                      theme.colorScheme.secondary.withValues(alpha: 0.28),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.black.withValues(alpha: 0.55),
                      Colors.black.withValues(alpha: 0.2),
                    ],
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                  ),
                ),
              ),
            ),
            Positioned(
              top: 18,
              left: 18,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: Colors.white.withValues(alpha: 0.18),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.24),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.photo_camera_outlined,
                      size: 16,
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'MRZ capture',
                      style: context.textStyle.labelSmall.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    result.givenNames.join(' '),
                    style: context.textStyle.titleLarge.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    result.surnames,
                    style: context.textStyle.titleMedium.copyWith(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      InfoChip(
                        icon: Icons.badge_outlined,
                        label: result.documentNumber,
                      ),
                      InfoChip(
                        icon: FontAwesomeIcons.passport,
                        label: _countryNameFromMrz(result.issuingCountry),
                      ),
                      InfoChip(
                        icon: Icons.flag_outlined,
                        label: _countryNameFromMrz(result.nationality),
                      ),
                      InfoChip(
                        icon: Icons.event_outlined,
                        label:
                            'EXP ${_formatDateShort(result.expiryDate) ?? '--'}',
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Positioned(
              right: 0,
              bottom: -5,
              child: FilledButton.tonalIcon(
                onPressed: onRetake,
                icon: const Icon(
                  Icons.camera_alt_outlined,
                  color: Colors.white,
                ),
                label: Text(
                  'Retake capture',
                  style: context.textStyle.bodyMedium.copyWith(
                    color: Colors.white,
                  ),
                ),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 15),
                  textStyle: context.textStyle.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(15),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (heroTag != null) {
      return Hero(tag: heroTag, child: preview);
    }
    return preview;
  }

  String? _formatDateShort(DateTime? date) {
    if (date == null) return null;
    final yy = (date.year % 100).toString().padLeft(2, '0');
    final mm = date.month.toString().padLeft(2, '0');
    return '$yy/$mm';
  }
}

// class ValiditySummary extends StatelessWidget {
//   const ValiditySummary({
//     super.key,
//     required this.validity,
//     required this.expiryPolicyOk,
//   });
//
//   final MrzValidity validity;
//   final bool expiryPolicyOk;
//
//   @override
//   Widget build(BuildContext context) {
//     final theme = Theme.of(context);
//     final expiryOk = validity.expiryDate && expiryPolicyOk;
//     final allChecksOk =
//         validity.documentNumber && validity.birthDate && expiryOk;
//     final chips = <Widget>[
//       _statusChip(
//         context,
//         label: 'Passport number',
//         ok: validity.documentNumber,
//       ),
//       _statusChip(context, label: 'Birth date', ok: validity.birthDate),
//       _statusChip(context, label: 'Expiry date', ok: expiryOk),
//     ];
//
//     final String? warningMessage;
//     if (!expiryPolicyOk) {
//       warningMessage =
//           'Passport expires within six months. Please ensure it meets your travel requirements.';
//     } else if (!allChecksOk) {
//       warningMessage =
//           'Some check digits did not validate. Please review before you continue.';
//     } else {
//       warningMessage = null;
//     }
//
//     final gradient = LinearGradient(
//       begin: Alignment.topLeft,
//       end: Alignment.bottomRight,
//       colors: [
//         theme.colorScheme.primary.withValues(alpha: 0.92),
//         theme.colorScheme.primaryContainer.withValues(alpha: 0.85),
//       ],
//     );
//
//     return Container(
//       padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
//       decoration: BoxDecoration(
//         borderRadius: BorderRadius.circular(26),
//         gradient: gradient,
//         border: Border.all(
//           color: theme.colorScheme.onPrimary.withValues(alpha: 0.08),
//         ),
//         boxShadow: [
//           BoxShadow(
//             color: theme.colorScheme.primary.withValues(alpha: 0.16),
//             blurRadius: 36,
//             offset: const Offset(0, 18),
//           ),
//         ],
//       ),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Row(
//             mainAxisAlignment: MainAxisAlignment.spaceBetween,
//             children: [
//               Text(
//                 'Validation summary',
//                 style: context.textStyle.titleMedium.copyWith(
//                   fontWeight: FontWeight.w700,
//                 ),
//               ),
//               Icon(
//                 allChecksOk
//                     ? Icons.verified_user_outlined
//                     : Icons.error_outline,
//                 color: allChecksOk
//                     ? Colors.white
//                     : theme.colorScheme.error,
//               ),
//             ],
//           ),
//           const SizedBox(height: 18),
//           Wrap(spacing: 10, runSpacing: 10, children: chips),
//           if (warningMessage != null) ...[
//             const SizedBox(height: 12),
//             Text(
//               warningMessage,
//               style: context.textStyle.bodySmall.copyWith(
//                 color: theme.colorScheme.error,
//               ),
//             ),
//           ],
//         ],
//       ),
//     );
//   }
//
//   Widget _statusChip(
//     BuildContext context, {
//     required String label,
//     required bool ok,
//   }) {
//     final colorScheme = Theme.of(context).colorScheme;
//     final onPrimary = colorScheme.onPrimary;
//     final accent = ok ? onPrimary : colorScheme.error;
//     final icon = ok ? Icons.check_circle : Icons.error_outline_rounded;
//     final text = ok ? 'Verified' : 'Needs review';
//     final background = ok
//         ? onPrimary.withValues(alpha: 0.18)
//         : colorScheme.error.withValues(alpha: 0.15);
//
//     return AnimatedContainer(
//       duration: const Duration(milliseconds: 200),
//       padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
//       decoration: BoxDecoration(
//         color: background,
//         borderRadius: BorderRadius.circular(18),
//         border: Border.all(color: accent.withValues(alpha: ok ? 0.45 : 0.6)),
//       ),
//       child: Row(
//         mainAxisSize: MainAxisSize.min,
//         children: [
//           Icon(icon, size: 18, color: accent),
//           const SizedBox(width: 10),
//           Column(
//             crossAxisAlignment: CrossAxisAlignment.start,
//             mainAxisSize: MainAxisSize.min,
//             children: [
//               Text(
//                 label,
//                 style: context.textStyle.bodySmall.copyWith(
//                   color: onPrimary,
//                   fontWeight: FontWeight.w700,
//                 ),
//               ),
//               Text(
//                 text,
//                 style: context.textStyle.labelSmall.copyWith(
//                   color: onPrimary.withValues(alpha: 0.8),
//                 ),
//               ),
//             ],
//           ),
//         ],
//       ),
//     );
//   }
// }

class ReviewFormShell extends StatelessWidget {
  const ReviewFormShell({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            theme.colorScheme.surface.withValues(alpha: 0.9),
            theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.65),
          ],
        ),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.22),
        ),
        boxShadow: [
          BoxShadow(
            color: theme.shadowColor.withValues(alpha: 0.08),
            blurRadius: 32,
            offset: const Offset(0, 20),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
      child: child,
    );
  }
}

class InfoChip extends StatelessWidget {
  const InfoChip({super.key, required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 16),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _PassportInfoBackground extends StatelessWidget {
  const _PassportInfoBackground();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return IgnorePointer(
      child: SizedBox.expand(
        child: Stack(
          children: [
            Positioned(
              top: -130,
              left: -90,
              child: _BlurOrb(
                size: 260,
                color: cs.primary.withValues(alpha: 0.28),
              ),
            ),
            Positioned(
              bottom: -160,
              right: -80,
              child: _BlurOrb(
                size: 260,
                color: cs.secondary.withValues(alpha: 0.24),
              ),
            ),
            Positioned(
              top: 220,
              right: -110,
              child: _BlurOrb(
                size: 210,
                color: cs.tertiary.withValues(alpha: 0.18),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BlurOrb extends StatelessWidget {
  const _BlurOrb({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
      ),
    );
  }
}
