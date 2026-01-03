import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:safar_cash/core/components/buttons.dart';
import 'package:safar_cash/core/extensions/context_extension.dart';
import 'package:safar_cash/features/auth/passport_verify/controllers/passport_verification_controller.dart';
import 'package:safar_cash/features/auth/passport_verify/passport_guide.dart';
import 'package:safar_cash/features/auth/passport_verify/views/passport_fake_scan_page.dart';
import 'package:safar_cash/features/auth/passport_verify/views/passport_info_page.dart';
import 'package:safar_cash/features/auth/passport_verify/views/passport_verification_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PassportVerificationDemoApp());
}

class PassportVerificationDemoApp extends StatelessWidget {
  const PassportVerificationDemoApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFFF26722);
    final theme = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: seed),
    );

    return ScreenUtilInit(
      designSize: const Size(390, 844),
      minTextAdapt: true,
      splitScreenMode: true,
      builder: (context, child) {
        return GetMaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Passport Verification Demo',
          theme: theme,
          initialBinding: BindingsBuilder(() {
            Get.put(PassportVerificationController());
          }),
          home: const _DemoHomePage(),
        );
      },
    );
  }
}

class _DemoHomePage extends StatelessWidget {
  const _DemoHomePage();

  void _startFlow() {
    Get.to<void>(() => PassportIntroPage(onContinue: _openCapture));
  }

  void _openCapture() {
    Get.off<void>(
      () => Scaffold(
        appBar: AppBar(title: const Text('Passport capture')),
        body: PassportVerificationPage(onVerified: _openFakeScan),
      ),
    );
  }

  void _openFakeScan() {
    Get.off<void>(
      () => PassportFakeScanPage(
        onFinished: () {
          Get.off<void>(
            () => PassportInfoPage(
              onConfirmed: _finishFlow,
              onRetake: _retakeFlow,
            ),
          );
        },
      ),
    );
  }

  void _finishFlow() {
    Get.until((route) => route.isFirst);
    Get.snackbar(
      'Done',
      'Passport verified (demo).',
      snackPosition: SnackPosition.BOTTOM,
      margin: const EdgeInsets.all(12),
    );
  }

  void _retakeFlow() {
    Get.off<void>(
      () => Scaffold(
        appBar: AppBar(title: const Text('Passport capture')),
        body: PassportVerificationPage(onVerified: _openFakeScan),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Passport Verification Demo')),
      body: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Standalone demo for the passport MRZ capture + review flow.',
                  style: context.textStyle.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                GradientButton(
                  text: 'Start',
                  enabled: true,
                  icon: Icons.document_scanner_outlined,
                  onTap: _startFlow,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
