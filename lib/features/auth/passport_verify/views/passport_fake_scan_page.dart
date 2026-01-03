import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:lottie/lottie.dart';
import 'package:safar_cash/core/components/lottie.dart';
import 'package:safar_cash/core/gen/assets.gen.dart';
import 'package:safar_cash/core/extensions/context_extension.dart';
import 'package:safar_cash/features/auth/passport_verify/controllers/passport_verification_controller.dart';

class PassportFakeScanPage extends StatefulWidget {
  const PassportFakeScanPage({super.key, this.onFinished});

  final VoidCallback? onFinished;

  @override
  State<PassportFakeScanPage> createState() => _PassportFakeScanPageState();
}

class _PassportFakeScanPageState extends State<PassportFakeScanPage> {
  static const Duration _fakeScanDelay = Duration(seconds: 2);
  late final PassportVerificationController _passportController =
      Get.find<PassportVerificationController>();

  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scheduleCompletion());
  }

  @override
  void didUpdateWidget(covariant PassportFakeScanPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.onFinished != widget.onFinished) {
      _scheduleCompletion();
    }
  }

  void _scheduleCompletion() {
    _timer?.cancel();
    if (_passportController.pendingMrzResult.value == null) {
      return;
    }
    _timer = Timer(_fakeScanDelay, () async {
      if (!mounted) return;
      await _passportController.moveToReviewStage();
      widget.onFinished?.call();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Scanning document',
                style: context.textStyle.titleLarge.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'We are validating the MRZ information from your passport photo.',
                style: context.textStyle.bodyMedium,
              ),
              const SizedBox(height: 24),
              Expanded(
                child: Obx(() {
                  final reviewFile = _passportController.pendingImageFile.value;
                  File? file;
                  if (reviewFile != null) {
                    file = reviewFile;
                  } else {
                    final snap = _passportController.capturedFile.value;
                    if (snap != null) {
                      file = File(snap.path);
                    }
                  }
                  return _FakeScanPreview(file: file);
                }),
              ),
              const SizedBox(height: 24),
              Text(
                'This usually takes just a few seconds.',
                style: context.textStyle.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FakeScanPreview extends StatelessWidget {
  const _FakeScanPreview({this.file});

  final File? file;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final borderRadius = BorderRadius.circular(26);
    final heroTag = file?.path;

    final preview = AspectRatio(
      aspectRatio: 16 / 9,
      child: Stack(
        alignment: Alignment.center,
        children: [
          ClipRRect(
            borderRadius: borderRadius,
            child: file != null
                ? Image.file(file!, fit: BoxFit.cover)
                : DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          theme.colorScheme.primary.withValues(alpha: 0.35),
                          theme.colorScheme.secondary.withValues(alpha: 0.25),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                  ),
          ),
          ClipRRect(
            borderRadius: borderRadius,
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
          Align(
            child: Lottie.asset(
              Assets.lottie.scanner,
              decoder: customDecoder,
              repeat: true,
            ),
          ),
        ],
      ),
    );

    if (heroTag != null) {
      return Hero(tag: heroTag, child: preview);
    }
    return preview;
  }
}
