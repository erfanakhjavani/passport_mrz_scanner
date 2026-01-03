import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:camera/camera.dart' as cam;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show DeviceOrientation;
import 'package:get/get.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image/image.dart' as img;
import 'package:permission_handler/permission_handler.dart';
import 'package:wechat_assets_picker/wechat_assets_picker.dart';
import 'package:safar_cash/core/components/dialogs/app_dialogs.dart';
import 'package:safar_cash/features/auth/passport_verify/models/mrz_parser.dart';
import 'package:safar_cash/features/auth/passport_verify/models/passport_data.dart';
import 'package:safar_cash/features/auth/passport_verify/utils/guide_geometry.dart';

import '../../../../core/gen/assets.gen.dart';

class PassportVerificationController extends GetxController
    with WidgetsBindingObserver, GetSingleTickerProviderStateMixin {
  PassportVerificationController();

  final Set<String> _ownedTempPaths = <String>{};

  final RxBool isBusy = false.obs;
  final RxBool isInitialized = false.obs;
  final RxBool isProcessing = false.obs;
  final RxBool isSuspendedForPicker = false.obs;
  final RxBool hasPermissions = false.obs;
  final RxBool permissionRequesting = false.obs;
  final Rxn<PermissionStatus> cameraPermissionStatus = Rxn<PermissionStatus>();
  final Rxn<PermissionStatus> galleryPermissionStatus = Rxn<PermissionStatus>();
  final RxnString permissionGuidance = RxnString();
  final RxnString cameraError = RxnString();
  final RxBool processingArrived = false.obs;
  final Rxn<cam.XFile> capturedFile = Rxn<cam.XFile>();
  final RxString mrzText = ''.obs;

  cam.CameraController? _cameraController;
  List<cam.CameraDescription> _cameras = [];
  Size? _previewSize;
  static Future<List<cam.CameraDescription>>? _cameraDiscovery;
  static List<cam.CameraDescription>? _cachedCameraList;
  Directory? _mrzTempDir;
  Uint8List? _reusableNv21Buffer;
  int _reusableNv21Width = 0;
  int _reusableNv21Height = 0;
  final Rxn<MrzResult> pendingMrzResult = Rxn<MrzResult>();
  final Rxn<File> pendingImageFile = Rxn<File>();
  PassportData? lastPassportData;
  bool _confirmationDialogVisible = false;
  final RxDouble confirmationProgress = 0.0.obs;
  final RxString confirmationStatus = 'Preparing passport data...'.obs;

  bool get isCameraPermanentlyDenied =>
      cameraPermissionStatus.value?.isPermanentlyDenied ?? false;

  bool get isGalleryPermanentlyDenied =>
      galleryPermissionStatus.value?.isPermanentlyDenied ?? false;

  late final TextRecognizer _textRecognizer;
  late final AnimationController processingController;
  late final Animation<Alignment> processingAlign;
  late final Animation<double> processingScale;
  late final Animation<double> processingRotation;

  VoidCallback? _onVerified;

  bool _useLowResPreview = false;
  bool _pendingLowResRestart = false;
  bool _streaming = false;
  bool _analyzing = false;
  int _goodStreak = 0;
  DateTime? _lastShotAt;
  DateTime _lastAnalyzeAt = DateTime.fromMillisecondsSinceEpoch(0);
  final Duration _analyzeInterval = const Duration(milliseconds: 350);
  final int _streakNeeded = 2;
  final Duration _cooldown = const Duration(milliseconds: 1200);

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    _textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);

    processingController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    processingAlign =
        AlignmentTween(
          begin: Alignment.bottomLeft,
          end: Alignment.center,
        ).animate(
          CurvedAnimation(
            parent: processingController,
            curve: Curves.easeInOutCubic,
          ),
        );
    processingScale = Tween<double>(begin: .5, end: 1.5).animate(
      CurvedAnimation(
        parent: processingController,
        curve: Curves.easeInOutCubic,
      ),
    );
    processingRotation = Tween<double>(begin: 1.57079632679, end: 0.0).animate(
      CurvedAnimation(
        parent: processingController,
        curve: Curves.easeInOutCubic,
      ),
    );
    processingController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        processingArrived.value = true;
        if (_onVerified != null) {
          Future.delayed(const Duration(seconds: 3), () => _onVerified?.call());
        }
      }
    });
  }

  @override
  void onReady() {
    super.onReady();
    initializeCamera();
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopSmartStream();
    unawaited(_cleanupOwnedTempFiles());
    final ctrl = _cameraController;
    _cameraController = null;
    ctrl?.dispose();
    processingController.dispose();
    _textRecognizer.close();
    final dir = _mrzTempDir;
    if (dir != null) {
      unawaited(_safeDelete(dir, recursive: true));
      _mrzTempDir = null;
    }
    super.onClose();
  }

  bool _isOwnedTempPath(String path) {
    if (path.isEmpty) return false;
    final root = Directory.systemTemp.path;
    return root.isNotEmpty && path.startsWith(root);
  }

  void _trackOwnedTempPath(String path) {
    if (_isOwnedTempPath(path)) {
      _ownedTempPaths.add(path);
    }
  }

  Future<void> _cleanupOwnedTempFiles() async {
    if (_ownedTempPaths.isEmpty) return;
    final paths = List<String>.from(_ownedTempPaths);
    _ownedTempPaths.clear();
    for (final path in paths) {
      try {
        await File(path).delete();
      } catch (_) {}
    }
  }

  Future<void> _deleteIfOwnedTemp(FileSystemEntity entity) async {
    if (entity is File) {
      if (!_isOwnedTempPath(entity.path)) return;
      _ownedTempPaths.remove(entity.path);
    }
    await _safeDelete(entity);
  }

  void registerOnVerified(VoidCallback? callback) {
    _onVerified = callback;
  }

  cam.CameraController? get cameraController => _cameraController;
  Animation<Alignment> get processingAlignment => processingAlign;
  Animation<double> get processingScaleAnimation => processingScale;
  Animation<double> get processingRotationAnimation => processingRotation;

  bool get hasCapturedFile => capturedFile.value != null;

  void setPreviewSize(Size size) {
    final current = _previewSize;
    if (current != null && current == size) return;
    _previewSize = size;
  }

  Future<void> initializeCamera() async {
    if (isBusy.value) return;
    isBusy.value = true;
    cameraError.value = null;
    bool shouldRestartLowRes = false;

    final granted = await _ensurePermissions();
    if (!granted) {
      isInitialized.value = false;
      isBusy.value = false;
      return;
    }

    try {
      if (_cachedCameraList != null) {
        _cameras = _cachedCameraList!;
      } else {
        _cameraDiscovery ??= cam.availableCameras();
        _cameras = await (_cameraDiscovery!);
        _cachedCameraList = _cameras;
      }

      if (_cameras.isEmpty) {
        throw cam.CameraException(
          'NoCamera',
          'No camera detected on this device.',
        );
      }

      final selectedCamera = _cameras.firstWhere(
        (c) => c.lensDirection == cam.CameraLensDirection.back,
        orElse: () => _cameras.first,
      );

      await _cameraController?.dispose();
      final controller = cam.CameraController(
        selectedCamera,
        _useLowResPreview
            ? cam.ResolutionPreset.medium
            : (Platform.isIOS
                  ? cam.ResolutionPreset.high
                  : cam.ResolutionPreset.veryHigh),
        enableAudio: false,
        imageFormatGroup: Platform.isIOS
            ? cam.ImageFormatGroup.bgra8888
            : cam.ImageFormatGroup.yuv420,
      );

      await controller.initialize();

      if (controller.value.hasError) {
        final description =
            controller.value.errorDescription ?? 'Unknown camera error';
        throw cam.CameraException('CameraValueError', description);
      }

      _cameraController = controller;
      await Future.delayed(const Duration(milliseconds: 120));
      isInitialized.value = true;
      cameraError.value = null;
      await _startSmartStream();
      shouldRestartLowRes = _pendingLowResRestart;
      _pendingLowResRestart = false;
    } on cam.CameraException catch (e, stack) {
      await _handleCameraInitializationFailure(e, stack);
    } catch (e, stack) {
      await _handleCameraInitializationFailure(e, stack);
    } finally {
      isBusy.value = false;
    }

    if (shouldRestartLowRes) {
      await _restartCamera(reason: 'ios-stream-retry');
    }
  }

  Future<void> _handleCameraInitializationFailure(
    Object error, [
    StackTrace? stack,
  ]) async {
    debugPrint('Camera init error: $error');
    if (stack != null) {
      debugPrint(stack.toString());
    }

    String message;
    if (error is cam.CameraException) {
      if (error.code == 'CameraAccessDenied' ||
          error.code == 'cameraPermission') {
        cameraPermissionStatus.value = PermissionStatus.denied;
        hasPermissions.value = false;
        permissionGuidance.value =
            'Camera access is disabled. Please enable it from Settings.';
      } else if (error.code == 'CameraAccessDeniedWithoutPrompt') {
        cameraPermissionStatus.value = PermissionStatus.permanentlyDenied;
        hasPermissions.value = false;
        permissionGuidance.value =
            'Camera access is disabled. Please enable it from Settings.';
      }
      message = _mapCameraException(error);
    } else if (error is StateError) {
      final textMessage = error.message;
      message = textMessage.isNotEmpty
          ? textMessage
          : 'Unable to start the camera. Please try again.';
    } else {
      message = 'Unable to start the camera. Please try again.';
    }

    _cameraDiscovery = null;
    _cachedCameraList = null;

    try {
      await _cameraController?.dispose();
    } catch (disposeError) {
      debugPrint('Camera dispose error: $disposeError');
    } finally {
      _cameraController = null;
    }

    isInitialized.value = false;
    _streaming = false;
    cameraError.value = message;
  }

  String _mapCameraException(cam.CameraException exception) {
    switch (exception.code) {
      case 'CameraAccessDenied':
      case 'cameraPermission':
        return 'Camera permission was denied. Allow access in Settings and try again.';
      case 'CameraAccessDeniedWithoutPrompt':
        return 'Camera permission is permanently denied. Open Settings to re-enable access.';
      case 'CameraInUse':
        return 'Camera is being used by another app. Close it and try again.';
      case 'CameraUnavailable':
      case 'CameraNotAvailable':
        return 'Camera is unavailable right now. Try again shortly or use the gallery.';
      case 'NoCamera':
        return 'No camera detected on this device. You can upload a passport photo from the gallery instead.';
      case 'CameraValueError':
        return exception.description ??
            'Camera reported an unexpected error. Please try again.';
      default:
        return exception.description ??
            'Unable to start the camera. Please try again.';
    }
  }

  Future<bool> _ensurePermissions() async {
    if (hasPermissions.value) {
      permissionGuidance.value = null;
      return true;
    }

    PermissionStatus camStatus = await Permission.camera.status;
    if (!camStatus.isGranted) {
      camStatus = await Permission.camera.request();
    }
    cameraPermissionStatus.value = camStatus;

    bool haveGallery = true;
    PermissionStatus? galleryStatus;

    if (Platform.isIOS) {
      try {
        galleryStatus = await Permission.photos.status;
        if (!galleryStatus.isGranted && !galleryStatus.isLimited) {
          galleryStatus = await Permission.photos.request();
        }
        haveGallery = galleryStatus.isGranted || galleryStatus.isLimited;
      } catch (_) {
        haveGallery = true;
      }
    } else {
      try {
        galleryStatus = await Permission.photos.status;
        if (!galleryStatus.isGranted) {
          galleryStatus = await Permission.photos.request();
        }
        if (!galleryStatus.isGranted) {
          galleryStatus = await Permission.storage.status;
          if (!galleryStatus.isGranted) {
            galleryStatus = await Permission.storage.request();
          }
        }
        haveGallery = galleryStatus.isGranted;
      } catch (_) {
        haveGallery = true;
      }
    }

    if (galleryStatus != null) {
      galleryPermissionStatus.value = galleryStatus;
    }

    hasPermissions.value = camStatus.isGranted && haveGallery;

    if (!hasPermissions.value) {
      if (camStatus.isPermanentlyDenied) {
        permissionGuidance.value =
            'Camera access is disabled. Please enable it from Settings.';
      } else if (!(galleryStatus?.isGranted ?? true) &&
          (galleryStatus?.isPermanentlyDenied ?? false)) {
        permissionGuidance.value =
            'Photo library access is disabled. Please enable it from Settings.';
      } else {
        permissionGuidance.value =
            'Please allow access to the camera and photo library to continue.';
      }
    } else {
      permissionGuidance.value = null;
    }

    return hasPermissions.value;
  }

  Future<bool> requestPermissions({bool openSettingsOnFail = false}) async {
    if (permissionRequesting.value) return hasPermissions.value;
    permissionRequesting.value = true;
    try {
      final granted = await _ensurePermissions();
      if (granted) {
        final ctrl = _cameraController;
        if (ctrl == null || !ctrl.value.isInitialized) {
          await initializeCamera();
        } else {
          await _startSmartStream();
        }
      } else if (openSettingsOnFail ||
          isCameraPermanentlyDenied ||
          isGalleryPermanentlyDenied) {
        await openAppSettings();
      }
      return granted;
    } finally {
      permissionRequesting.value = false;
    }
  }

  Future<void> pickFromGallery() async {
    if (isSuspendedForPicker.value) return;
    isSuspendedForPicker.value = true;
    try {
      final granted = await requestPermissions();
      if (!granted) {
        debugPrint('Gallery pick aborted: permissions missing');
        return;
      }
      await pausePreview();
      final File? original = await _openGalleryPicker();
      if (original != null) {
        final mrz = await _recognizeMrzFromFile(original);
        if (mrz != null) {
          mrzText.value = mrz;
          capturedFile.value = cam.XFile(original.path);
          _trackOwnedTempPath(original.path);
          await _confirmSelection(recognizedMrz: mrz);
        } else {
          mrzText.value = '';
          Get.showSnackbar(
            const GetSnackBar(
              message: 'Could not read MRZ from image',
              duration: Duration(seconds: 2),
            ),
          );
          capturedFile.value = null;
          await _restartCamera(reason: 'gallery-mrz-miss');
        }
      } else {
        await _restartCamera(reason: 'gallery-cancelled');
      }
    } catch (e) {
      debugPrint('Gallery pick error: $e');
      await _restartCamera(reason: 'gallery-error');
    } finally {
      if (!hasPermissions.value) {
        await _restartCamera(reason: 'gallery-permission');
      }
      isSuspendedForPicker.value = false;
    }
  }

  Future<void> pausePreview() async {
    try {
      final ctrl = _cameraController;
      if (ctrl != null &&
          ctrl.value.isInitialized &&
          !ctrl.value.isPreviewPaused) {
        debugPrint('PassportVerify: pausing preview');
        await ctrl.pausePreview();
        await _stopSmartStream();
      }
    } catch (_) {}
  }

  Future<void> resumePreview() async =>
      _reactivateCamera(reason: 'resumePreview');

  Future<void> capturePhoto() async {
    final ctrl = _cameraController;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    if (isBusy.value) return;
    isBusy.value = true;
    try {
      if (ctrl.value.isTakingPicture) return;
      final file = await ctrl.takePicture();
      final Size previewSize =
          _previewSize ?? Get.context?.size ?? const Size(1080, 1920);
      final cropped = await _cropToGuide(File(file.path), previewSize);
      if (cropped.path != file.path) {
        unawaited(_safeDelete(File(file.path)));
      }
      _trackOwnedTempPath(cropped.path);
      capturedFile.value = cam.XFile(cropped.path);
      await _confirmSelection(
        recognizedMrz: mrzText.value.isEmpty ? null : mrzText.value,
      );
    } catch (e) {
      debugPrint('Capture error: $e');
      Get.showSnackbar(
        GetSnackBar(
          message: 'Capture failed: $e',
          duration: const Duration(seconds: 2),
        ),
      );
      await resumePreview();
    } finally {
      isBusy.value = false;
    }
  }

  Future<void> _confirmSelection({String? recognizedMrz}) async {
    final cam.XFile? snap = capturedFile.value;
    if (snap == null) return;

    final candidate = (recognizedMrz ?? mrzText.value).trim();
    if (candidate.isEmpty) {
      Get.showSnackbar(
        const GetSnackBar(
          message: 'MRZ not found. Please try again.',
          duration: Duration(seconds: 2),
        ),
      );
      await cancelSelection();
      return;
    }

    mrzText.value = candidate;
    processingArrived.value = false;
    isProcessing.value = false;

    // Avoid aggressive snackbar closes that can throw when controller isn't ready.
    if (Get.isSnackbarOpen) {
      try {
        Get.closeCurrentSnackbar();
      } catch (_) {}
    }
    // Skip the MRZ "reading" dialog to avoid extra navigation.

    try {
      final imageFile = File(snap.path);
      final reviewResult = await _prepareMrzReview(imageFile, candidate);
      if (reviewResult == null) {
        await _restartCamera(reason: 'mrz-parse');
        return;
      }

      await _persistDraft(imageFile, reviewResult);

      await pausePreview();
      await _stopSmartStream();
      await Future.delayed(const Duration(milliseconds: 600));

      // پس از آماده شدن، فقط دیالوگ را ببند و کنترل را به صفحه بعدی بسپار
      if (Get.isDialogOpen ?? false) {
        Get.back<void>();
      }

      _onVerified?.call();
    } catch (e, stack) {
      debugPrint('Confirm selection error: $e\n$stack');
      await _restartCamera(reason: 'confirm-error');
    } finally {
      if (Get.isDialogOpen ?? false) {
        Get.back<void>();
      }
      isProcessing.value = false;
    }
  }

  Future<void> finishProcessing({bool restartCamera = true}) async {
    isProcessing.value = false;
    processingArrived.value = false;
    processingController.reset();
    capturedFile.value = null;
    pendingMrzResult.value = null;
    pendingImageFile.value = null;
    mrzText.value = '';
    cameraError.value = null;
    await _cleanupOwnedTempFiles();

    if (!restartCamera) {
      await _stopSmartStream();
      final ctrl = _cameraController;
      if (ctrl != null && ctrl.value.isInitialized) {
        try {
          await ctrl.pausePreview();
        } catch (_) {}
      }
      return;
    }

    final ctrl = _cameraController;
    if (ctrl != null && ctrl.value.isInitialized) {
      if (ctrl.value.isPreviewPaused) {
        try {
          await ctrl.resumePreview();
        } catch (_) {}
      }
      await _startSmartStream();
    } else {
      await initializeCamera();
    }
  }

  Future<void> cancelSelection() async {
    final snap = capturedFile.value;
    if (snap != null) {
      await _deleteIfOwnedTemp(File(snap.path));
    }
    capturedFile.value = null;
    pendingMrzResult.value = null;
    pendingImageFile.value = null;
    processingArrived.value = false;
    isProcessing.value = false;
    mrzText.value = '';
    final ctrl = _cameraController;
    if (ctrl != null && ctrl.value.isInitialized) {
      if (ctrl.value.isPreviewPaused) {
        try {
          await ctrl.resumePreview();
        } catch (_) {}
      }
      await _startSmartStream();
    } else {
      await initializeCamera();
    }
  }

  Future<void> _startSmartStream() async {
    final ctrl = _cameraController;
    if (ctrl == null || !ctrl.value.isInitialized || _streaming) return;
    try {
      await ctrl.startImageStream(_onImage);
      _streaming = true;
      _goodStreak = 0;
    } catch (e) {
      debugPrint('startImageStream error: $e');
      _streaming = false;
      if (Platform.isIOS && !_useLowResPreview) {
        _useLowResPreview = true;
        debugPrint(
          'PassportVerify: retrying camera stream on iOS with lower resolution',
        );
        if (isBusy.value) {
          _pendingLowResRestart = true;
        } else {
          await _restartCamera(reason: 'ios-stream-retry');
        }
      }
    }
  }

  Future<void> _stopSmartStream() async {
    final ctrl = _cameraController;
    if (ctrl == null) return;
    try {
      if (_streaming) {
        await ctrl.stopImageStream();
        debugPrint('PassportVerify: stopped image stream');
      }
    } catch (e) {
      debugPrint('stopImageStream error: $e');
    } finally {
      _streaming = false;
      _analyzing = false;
    }
  }

  Future<File?> _openGalleryPicker() async {
    final ctx = Get.context;
    if (ctx == null) return null;

    try {
      final theme = Theme.of(ctx);
      final colorScheme = theme.colorScheme;
      final pickerTheme = theme.copyWith(
        scaffoldBackgroundColor: colorScheme.surfaceContainerHighest.withValues(
          alpha: 0.95,
        ),
        colorScheme: colorScheme.copyWith(
          surface: colorScheme.surfaceContainerHigh,
          primary: colorScheme.primary,
          secondary: colorScheme.secondary,
        ),
        appBarTheme: theme.appBarTheme.copyWith(
          backgroundColor: colorScheme.surfaceContainerHigh.withValues(
            alpha: 0.92,
          ),
          foregroundColor: colorScheme.onSurface,
          elevation: 0,
          centerTitle: true,
          titleTextStyle: theme.textTheme.titleMedium?.copyWith(
            color: colorScheme.onSurface,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
        ),
        floatingActionButtonTheme: theme.floatingActionButtonTheme.copyWith(
          backgroundColor: colorScheme.primary,
          foregroundColor: colorScheme.onPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: colorScheme.primary,
            textStyle: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w600,
              letterSpacing: 0.15,
            ),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: colorScheme.primary,
            foregroundColor: colorScheme.onPrimary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            textStyle: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        chipTheme: theme.chipTheme.copyWith(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          backgroundColor: colorScheme.surfaceContainerHigh.withValues(
            alpha: 0.6,
          ),
          selectedColor: colorScheme.primary.withValues(alpha: 0.18),
          labelStyle: theme.textTheme.labelMedium?.copyWith(
            color: colorScheme.onSurface,
          ),
        ),
      );

      final List<AssetEntity>? result = await AssetPicker.pickAssets(
        ctx,
        pickerConfig: AssetPickerConfig(
          maxAssets: 1,
          gridCount: 3,
          pageSize: 90,
          requestType: RequestType.image,
          filterOptions: FilterOptionGroup(
            imageOption: const FilterOption(needTitle: true),
            orders: const [
              OrderOption(type: OrderOptionType.updateDate, asc: false),
            ],
          ),
          specialPickerType: SpecialPickerType.noPreview,
          textDelegate: const EnglishAssetPickerTextDelegate(),
          pickerTheme: pickerTheme,
        ),
      );
      final AssetEntity? asset = result != null && result.isNotEmpty
          ? result.first
          : null;
      if (asset == null) return null;
      final file = await asset.file;
      if (file == null) return null;
      // Skip manual crop; just return the picked file (after baking orientation).
      return await _bakeOrientationIfNeeded(file);
    } catch (e, stack) {
      debugPrint('Custom gallery picker error: $e\n$stack');
      return null;
    }
  }

  Future<MrzResult?> _prepareMrzReview(File image, String mrz) async {
    final parsed = MrzParser.tryParse(mrz);
    if (parsed == null) {
      Get.showSnackbar(
        const GetSnackBar(
          message: 'MRZ format could not be parsed. Please try again.',
          duration: Duration(seconds: 3),
        ),
      );
      return null;
    }
    pendingMrzResult.value = parsed;
    pendingImageFile.value = image;
    return parsed;
  }

  Future<File> _bakeOrientationIfNeeded(File file) async {
    final outPath =
        '${Directory.systemTemp.path}/sc_passport_${DateTime.now().microsecondsSinceEpoch}.jpg';
    final outFile = File(outPath);
    try {
      final bytes = await file.readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded != null) {
        final oriented = img.bakeOrientation(decoded);
        await outFile.writeAsBytes(
          img.encodeJpg(oriented, quality: 95),
          flush: true,
        );
        _trackOwnedTempPath(outPath);
        return outFile;
      }
    } catch (_) {}

    try {
      final copied = await file.copy(outPath);
      _trackOwnedTempPath(outPath);
      return copied;
    } catch (_) {
      return file;
    }
  }

  Future<bool> confirmMrzDetails(
    MrzResult result, {
    bool restartCamera = false,
  }) async {
    if (!result.hasMinimumExpiry) {
      Get.showSnackbar(
        const GetSnackBar(
          message:
              'Passport expires within six months. Please double-check before continuing.',
          duration: Duration(seconds: 3),
        ),
      );
    }
    pendingMrzResult.value = result;
    final imageFile =
        pendingImageFile.value ??
        (capturedFile.value != null ? File(capturedFile.value!.path) : null);
    if (imageFile == null) {
      await _presentPassportError(
        'Passport image is missing. Please retake the capture.',
      );
      return false;
    }

    lastPassportData = _mapToPassportData(result);
    _updateConfirmationProgress(0.05, 'Preparing passport data...');

    try {
      isProcessing.value = true;
      _showConfirmationDialog();
      _updateConfirmationProgress(0.35, 'Validating MRZ...');
      await Future.delayed(const Duration(milliseconds: 700));
      _updateConfirmationProgress(0.7, 'Preparing review details...');
      await Future.delayed(const Duration(milliseconds: 450));
      _updateConfirmationProgress(1.0, 'Passport verified');
      await Future.delayed(const Duration(milliseconds: 250));
      await _deleteIfOwnedTemp(imageFile);
      await finishProcessing(restartCamera: restartCamera);
      return true;
    } catch (e) {
      debugPrint('confirmMrzDetails error: $e');
      await _presentPassportError('Unexpected error confirming passport.');
      return false;
    } finally {
      isProcessing.value = false;
      _dismissConfirmationDialog();
    }
  }

  PassportData _mapToPassportData(MrzResult result) {
    String formatDate(DateTime? value) {
      if (value == null) return '';
      return '${value.year.toString().padLeft(4, '0')}-'
          '${value.month.toString().padLeft(2, '0')}-'
          '${value.day.toString().padLeft(2, '0')}';
    }

    return PassportData(
      documentCode: result.documentCode,
      issuingCountry: result.issuingCountry,
      surname: result.surnames,
      givenNames: result.givenNames.join(' '),
      passportNumber: result.documentNumber,
      nationality: result.nationality,
      birthDate: formatDate(result.birthDate),
      sex: result.sex,
      expiryDate: formatDate(result.expiryDate),
      personalNumber: result.optionalData,
      rawMrz: result.raw,
    );
  }

  Future<void> _persistDraft(File image, MrzResult result) async {
    final data = _mapToPassportData(result);
    lastPassportData = data;
    // Demo app: keep draft only in memory.
  }

  Future<void> _presentPassportError(String message) async {
    _dismissConfirmationDialog();
    await Future.delayed(const Duration(milliseconds: 80));
    await Get.dialog<void>(
      Builder(
        builder: (dialogContext) {
          final scheme = Theme.of(dialogContext).colorScheme;
          return GlassDialog(
            accent: scheme.error,
            child: DialogMessageContent(
              title: 'Passport verification',
              message: message,
              type: DialogMessageType.error,
              primaryLabel: 'OK',
              onPrimaryTap: () {
                try {
                  Navigator.of(dialogContext, rootNavigator: true).pop();
                } catch (_) {
                  try {
                    Get.back<void>();
                  } catch (_) {}
                }
              },
            ),
          );
        },
      ),
      barrierDismissible: true,
    );
  }

  Future<void> moveToReviewStage() async {
    final mrz = pendingMrzResult.value;
    final imageFile =
        pendingImageFile.value ??
        (capturedFile.value != null ? File(capturedFile.value!.path) : null);

    if (mrz != null && imageFile != null) {
      lastPassportData = _mapToPassportData(mrz);
      return;
    }
  }

  Future<void> _reactivateCamera({String reason = ''}) async {
    final ctrl = _cameraController;
    final tag = reason.isEmpty ? '' : ' ($reason)';
    if (ctrl == null) {
      debugPrint('PassportVerify: controller null$tag -> reinitialize');
      await initializeCamera();
      return;
    }

    if (!ctrl.value.isInitialized) {
      debugPrint(
        'PassportVerify: controller not initialized$tag -> reinitialize',
      );
      await initializeCamera();
      return;
    }

    if (ctrl.value.isPreviewPaused) {
      try {
        debugPrint('PassportVerify: resuming preview$tag');
        await ctrl.resumePreview();
      } catch (e) {
        debugPrint('PassportVerify: resume failed$tag -> $e -> reinitialize');
        await initializeCamera();
        return;
      }
    }
    if (!_streaming) {
      debugPrint('PassportVerify: restarting stream$tag');
      await _startSmartStream();
    }
  }

  void _showConfirmationDialog() {
    if (_confirmationDialogVisible) return;
    _confirmationDialogVisible = true;
    Get.dialog(
      Builder(
        builder: (dialogContext) {
          final scheme = Theme.of(dialogContext).colorScheme;
          return Obx(() {
            final progress = confirmationProgress.value.clamp(0.0, 1.0);
            final status = confirmationStatus.value;
            return GlassDialog(
              accent: scheme.primary,
              child: DialogProgressContent(
                title: 'Submitting passport',
                status: status,
                progress: progress,
                accent: scheme.primary,
                lottieAsset: Assets.lottie.uploadFiles,
              ),
            );
          });
        },
      ),
      barrierDismissible: false,
    );
  }

  void _dismissConfirmationDialog() {
    if (!_confirmationDialogVisible) return;
    if (Get.isDialogOpen ?? false) {
      try {
        Navigator.of(Get.overlayContext!, rootNavigator: true).pop();
      } catch (_) {
        try {
          Get.back<void>();
        } catch (_) {}
      }
    }
    _confirmationDialogVisible = false;
  }

  void _updateConfirmationProgress(double value, String message) {
    confirmationProgress.value = value.clamp(0.0, 1.0);
    if (message.isNotEmpty) {
      confirmationStatus.value = message;
    }
  }

  Future<void> _restartCamera({String reason = ''}) async {
    final tag = reason.isEmpty ? '' : ' ($reason)';
    debugPrint('PassportVerify: restarting camera$tag');
    await _stopSmartStream();
    final ctrl = _cameraController;
    _pendingLowResRestart = false;
    capturedFile.value = null;
    pendingMrzResult.value = null;
    pendingImageFile.value = null;
    mrzText.value = '';
    _cameraController = null;
    if (ctrl != null) {
      try {
        await ctrl.dispose();
      } catch (e) {
        debugPrint('PassportVerify: dispose failed$tag -> $e');
      }
    }
    isInitialized.value = false;
    _streaming = false;
    _analyzing = false;
    await initializeCamera();
  }

  Future<void> _onImage(cam.CameraImage image) async {
    final now = DateTime.now();
    if (now.difference(_lastAnalyzeAt) < _analyzeInterval) return;
    _lastAnalyzeAt = now;
    if (_analyzing) return;
    _analyzing = true;
    try {
      final mrz = await _detectMrz(image);
      final found = mrz != null;
      _goodStreak = found ? (_goodStreak + 1) : 0;
      final ready = found && _goodStreak >= _streakNeeded;
      final cooldownOver =
          _lastShotAt == null || now.difference(_lastShotAt!) > _cooldown;
      if (ready &&
          cooldownOver &&
          !isProcessing.value &&
          capturedFile.value == null) {
        _lastShotAt = now;
        final String recognizedMrz = mrz;
        mrzText.value = recognizedMrz;
        await _stopSmartStream();
        await Future.delayed(const Duration(milliseconds: 120));
        await capturePhoto();
      }
    } catch (e, stack) {
      debugPrint('MRZ analyze error: $e\n$stack');
      _goodStreak = 0;
    } finally {
      _analyzing = false;
    }
  }

  Future<String?> _detectMrz(cam.CameraImage image) async {
    final input = _buildInputImage(image);
    if (input == null) return null;
    final recognizedText = await _textRecognizer.processImage(input);
    return _extractMrz(recognizedText);
  }

  Future<String?> _recognizeMrzFromFile(File file) async {
    try {
      final direct = await _runTextRecognition(file);
      if (direct != null) return direct;

      final band = await _extractMrzBand(file);
      if (band != null) {
        try {
          final bandResult = await _runTextRecognition(band);
          if (bandResult != null) return bandResult;
        } finally {
          unawaited(_safeDelete(band));
        }
      }
    } catch (e, stack) {
      debugPrint('MRZ from file error: $e\n$stack');
    }
    return null;
  }

  Future<String?> _runTextRecognition(File file) async {
    final input = InputImage.fromFile(file);
    final recognizedText = await _textRecognizer.processImage(input);
    return _extractMrz(recognizedText);
  }

  Future<Directory> _ensureMrzTempDir() async {
    final cached = _mrzTempDir;
    if (cached != null) return cached;
    final dir = await Directory.systemTemp.createTemp('mrz_band_');
    _mrzTempDir = dir;
    return dir;
  }

  Future<File?> _extractMrzBand(File file) async {
    try {
      if (!await file.exists()) return null;
      final tempDir = await _ensureMrzTempDir();
      final bandPath = await compute(_extractMrzBandTask, {
        'path': file.path,
        'tempDir': tempDir.path,
      });
      if (bandPath == null) return null;
      return File(bandPath);
    } catch (e) {
      debugPrint('extractMrzBand error: $e');
      return null;
    }
  }

  Future<void> _safeDelete(
    FileSystemEntity entity, {
    bool recursive = false,
  }) async {
    try {
      await entity.delete(recursive: recursive);
    } catch (_) {}
  }

  InputImage? _buildInputImage(cam.CameraImage image) {
    final ctrl = _cameraController;
    if (ctrl == null) return null;

    final rotation = _inputImageRotation(ctrl);

    if (image.format.group == cam.ImageFormatGroup.bgra8888) {
      final plane = image.planes.first;
      final metadata = InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: InputImageFormat.bgra8888,
        bytesPerRow: plane.bytesPerRow,
      );
      return InputImage.fromBytes(bytes: plane.bytes, metadata: metadata);
    }

    if (image.format.group == cam.ImageFormatGroup.yuv420) {
      final bytes = _convertYuv420ToNv21(image);
      if (bytes == null || bytes.isEmpty) return null;
      final metadata = InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: InputImageFormat.nv21,
        bytesPerRow: image.planes.first.bytesPerRow,
      );
      return InputImage.fromBytes(bytes: bytes, metadata: metadata);
    }

    if (image.format.group == cam.ImageFormatGroup.nv21) {
      final plane = image.planes.first;
      final metadata = InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: InputImageFormat.nv21,
        bytesPerRow: plane.bytesPerRow,
      );
      return InputImage.fromBytes(bytes: plane.bytes, metadata: metadata);
    }

    return null;
  }

  InputImageRotation _inputImageRotation(cam.CameraController ctrl) {
    final sensorOrientation = ctrl.description.sensorOrientation;
    final deviceOrientation = ctrl.value.deviceOrientation;
    final lensDirection = ctrl.description.lensDirection;

    final rotationDegrees = _computeImageRotation(
      deviceOrientation,
      sensorOrientation,
      lensDirection,
    );

    return InputImageRotationValue.fromRawValue(rotationDegrees) ??
        InputImageRotation.rotation0deg;
  }

  int _computeImageRotation(
    DeviceOrientation deviceOrientation,
    int sensorOrientation,
    cam.CameraLensDirection lensDirection,
  ) {
    int orientation;
    switch (deviceOrientation) {
      case DeviceOrientation.portraitUp:
        orientation = 0;
        break;
      case DeviceOrientation.landscapeRight:
        orientation = 90;
        break;
      case DeviceOrientation.portraitDown:
        orientation = 180;
        break;
      case DeviceOrientation.landscapeLeft:
        orientation = 270;
        break;
    }

    if (lensDirection == cam.CameraLensDirection.front) {
      return (sensorOrientation + orientation) % 360;
    }
    return (sensorOrientation - orientation + 360) % 360;
  }

  Uint8List? _convertYuv420ToNv21(cam.CameraImage image) {
    if (image.planes.length < 3) return null;

    final int width = image.width;
    final int height = image.height;
    final int ySize = width * height;
    final int uvSize = width * height ~/ 2;

    final int expectedLength = ySize + uvSize;
    final bool needsNewBuffer =
        _reusableNv21Buffer == null ||
        _reusableNv21Width != width ||
        _reusableNv21Height != height ||
        _reusableNv21Buffer!.length < expectedLength;
    if (needsNewBuffer) {
      _reusableNv21Width = width;
      _reusableNv21Height = height;
      _reusableNv21Buffer = Uint8List(expectedLength);
    }
    final Uint8List buffer = _reusableNv21Buffer!;

    buffer.setRange(0, ySize, image.planes[0].bytes);

    final planeU = image.planes[1];
    final planeV = image.planes[2];
    final bytesU = planeU.bytes;
    final bytesV = planeV.bytes;
    final int uvRowStride = planeU.bytesPerRow;
    final int uvPixelStride = planeU.bytesPerPixel ?? 1;

    int offset = ySize;
    for (int row = 0; row < height ~/ 2; row++) {
      final int rowOffset = row * uvRowStride;
      for (int col = 0; col < width ~/ 2; col++) {
        final int colOffset = col * uvPixelStride;
        final int uIndex = rowOffset + colOffset;
        final int vIndex = rowOffset + colOffset;
        if (uIndex >= bytesU.length || vIndex >= bytesV.length) {
          break;
        }
        if (offset + 1 >= expectedLength) {
          break;
        }
        buffer[offset++] = bytesV[vIndex];
        buffer[offset++] = bytesU[uIndex];
      }
    }

    if (offset < expectedLength) {
      buffer.fillRange(offset, expectedLength, 0);
    }

    return Uint8List.view(buffer.buffer, 0, expectedLength);
  }

  String? _extractMrz(RecognizedText recognizedText) {
    final lines = <String>[];

    void addLine(String raw) {
      final normalized = _normalizeMrzLine(raw);
      if (normalized.isEmpty) return;
      if (lines.isEmpty || lines.last != normalized) {
        lines.add(normalized);
      }
    }

    for (final block in recognizedText.blocks) {
      for (final line in block.lines) {
        addLine(line.text);
      }
    }

    if (recognizedText.text.isNotEmpty) {
      for (final rawLine in recognizedText.text.split(RegExp(r'\r?\n'))) {
        addLine(rawLine);
      }
    }

    if (lines.length < 2) return null;

    for (int i = 0; i < lines.length - 1; i++) {
      final l1 = lines[i];
      final l2 = lines[i + 1];
      if (_looksLikeMrzLine(l1) && _looksLikeMrzLine(l2)) {
        return '$l1\n$l2';
      }
    }

    for (int i = 0; i < lines.length - 2; i++) {
      final l1 = lines[i];
      final l2 = lines[i + 1];
      final l3 = lines[i + 2];
      if (_looksLikeMrzLine(l1) &&
          _looksLikeMrzLine(l2) &&
          _looksLikeMrzLine(l3)) {
        return '$l1\n$l2\n$l3';
      }
    }

    return null;
  }

  String _normalizeMrzLine(String value) {
    final upper = value.toUpperCase();
    return upper.replaceAll(RegExp(r'[^A-Z0-9<]'), '');
  }

  bool _looksLikeMrzLine(String value) {
    if (value.length < 30 || value.length > 44) return false;
    if (!value.contains('<')) return false;
    if (!value.contains('<<')) return false;
    return RegExp(r'^[A-Z0-9<]+$').hasMatch(value);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final ctrl = _cameraController;
    if (ctrl == null) return;

    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      pausePreview();
    } else if (state == AppLifecycleState.resumed) {
      _ensurePermissions().then((granted) {
        if (!granted) {
          return;
        }
        if (!ctrl.value.isInitialized) {
          initializeCamera();
        } else {
          resumePreview();
        }
      });
    } else if (state == AppLifecycleState.detached) {
      ctrl.dispose();
    }
  }

  Future<File> _cropToGuide(File originalFile, Size previewSize) async {
    if (!await originalFile.exists()) return originalFile;
    if (previewSize.width <= 0 || previewSize.height <= 0) {
      return originalFile;
    }

    final cropPath = await compute(_cropImageToGuide, {
      'path': originalFile.path,
      'previewW': previewSize.width,
      'previewH': previewSize.height,
      'margin': GuideGeometry.margin,
      'aspect': GuideGeometry.aspect,
    });
    if (cropPath == null) return originalFile;
    return File(cropPath);
  }
}

Future<String?> _cropImageToGuide(Map<String, dynamic> args) async {
  final path = args['path'] as String?;
  if (path == null || path.isEmpty) return null;
  final double previewW = (args['previewW'] as num).toDouble();
  final double previewH = (args['previewH'] as num).toDouble();
  final double margin = (args['margin'] as num).toDouble();
  final double aspect = (args['aspect'] as num).toDouble();

  try {
    final file = File(path);
    if (!await file.exists()) return null;
    final bytes = await file.readAsBytes();
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return null;

    final oriented = img.bakeOrientation(decoded);

    final double maxW = previewW - margin * 2;
    final double maxH = previewH - margin * 2;
    double guideW = maxW;
    double guideH = guideW / aspect;
    if (guideH > maxH) {
      guideH = maxH;
      guideW = guideH * aspect;
    }
    final double guideLeft = (previewW - guideW) / 2;
    final double guideTop = (previewH - guideH) / 2;

    final double dstAspect = previewW / previewH;
    final double srcAspect = oriented.width / oriented.height;

    late final double contentW;
    late final double contentH;
    late final double contentLeft;
    late final double contentTop;

    if (srcAspect > dstAspect) {
      contentW = previewW;
      contentH = contentW / srcAspect;
      contentLeft = 0;
      contentTop = (previewH - contentH) / 2;
    } else {
      contentH = previewH;
      contentW = contentH * srcAspect;
      contentLeft = (previewW - contentW) / 2;
      contentTop = 0;
    }

    final double scaleX = oriented.width / contentW;
    final double scaleY = oriented.height / contentH;

    final double cropLeft = (guideLeft - contentLeft) * scaleX;
    final double cropTop = (guideTop - contentTop) * scaleY;
    final double cropWidth = guideW * scaleX;
    final double cropHeight = guideH * scaleY;

    final int cropX = cropLeft
        .clamp(0.0, (oriented.width - 1).toDouble())
        .round();
    final int cropY = cropTop
        .clamp(0.0, (oriented.height - 1).toDouble())
        .round();
    final int cropW = cropWidth
        .clamp(1.0, (oriented.width - cropX).toDouble())
        .round();
    final int cropH = cropHeight
        .clamp(1.0, (oriented.height - cropY).toDouble())
        .round();

    if (cropX == 0 &&
        cropY == 0 &&
        cropW == oriented.width &&
        cropH == oriented.height) {
      return path;
    }

    final cropped = img.copyCrop(
      oriented,
      x: cropX,
      y: cropY,
      width: cropW,
      height: cropH,
    );

    final encoded = img.encodeJpg(cropped, quality: 90);
    final dotIndex = path.lastIndexOf('.');
    final outPath = dotIndex > 0
        ? '${path.substring(0, dotIndex)}_cropped.jpg'
        : '${path}_cropped.jpg';
    final outFile = File(outPath);
    await outFile.writeAsBytes(encoded, flush: true);
    return outPath;
  } catch (_) {
    return null;
  }
}

Future<String?> _extractMrzBandTask(Map<String, dynamic> args) async {
  final path = args['path'] as String?;
  final tempDir = args['tempDir'] as String?;
  if (path == null || tempDir == null) return null;

  try {
    final bytes = await File(path).readAsBytes();
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return null;

    final oriented = img.bakeOrientation(decoded);
    final int height = oriented.height;
    final int width = oriented.width;
    // Capture a slightly taller band to keep MRZ fully included on various crops
    const double bandPortion = 0.36;
    const int minBand = 120;
    final int mrzHeight = (height * bandPortion).round().clamp(minBand, height);
    final int mrzTop = (height - mrzHeight).clamp(0, height - 1);

    final band = img.copyCrop(
      oriented,
      x: 0,
      y: mrzTop,
      width: width,
      height: mrzHeight,
    );

    // Preprocess to boost OCR reliability: grayscale, upscale, and increase contrast.
    var processed = img.grayscale(band);
    final targetWidth = math.min(2200, (processed.width * 1.6).round());
    processed = img.copyResize(
      processed,
      width: targetWidth,
      height: (processed.height * (targetWidth / processed.width)).round(),
    );
    img.adjustColor(processed, contrast: 190, brightness: 12);
    img.gaussianBlur(processed, radius: 0);

    final encoded = img.encodeJpg(processed, quality: 95);
    final outFile = File(
      '$tempDir/mrz_${DateTime.now().microsecondsSinceEpoch}.jpg',
    );
    await outFile.writeAsBytes(encoded, flush: true);
    return outFile.path;
  } catch (_) {
    return null;
  }
}
