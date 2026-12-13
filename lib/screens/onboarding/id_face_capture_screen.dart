import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../models/face_verification_models.dart';
import '../../services/face_verification_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/registration_nav_header.dart';

/// Captures the facial photo printed on a user's ID card using the rear camera,
/// displays a review screen with Retake / Confirm options, and extracts the
/// temporary cropped face image on-device (no OCR or external upload).
class IdFaceCaptureScreen extends StatefulWidget {
  final FaceVerificationService faceVerificationService;

  const IdFaceCaptureScreen({
    super.key,
    required this.faceVerificationService,
  });

  @override
  State<IdFaceCaptureScreen> createState() => _IdFaceCaptureScreenState();
}

class _IdFaceCaptureScreenState extends State<IdFaceCaptureScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  File? _capturedFile;
  bool _initializing = true;
  bool _extracting = false;
  String? _cameraError;
  String? _extractionError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initCamera();
  }

  Future<void> _initCamera() async {
    if (mounted) {
      setState(() {
        _initializing = true;
        _cameraError = null;
      });
    }

    final status = await Permission.camera.request();
    if (!status.isGranted) {
      if (mounted) {
        setState(() {
          _cameraError =
              'Camera permission is required to capture the face photo on your ID. '
              'Please enable it in your device settings.';
          _initializing = false;
        });
      }
      return;
    }

    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (mounted) {
          setState(() {
            _cameraError = 'No camera found on this device.';
            _initializing = false;
          });
        }
        return;
      }

      final backCamera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      final previous = _controller;
      _controller = null;
      await previous?.dispose();

      final controller = CameraController(
        backCamera,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await controller.initialize();

      if (!mounted) {
        await controller.dispose();
        return;
      }

      setState(() {
        _controller = controller;
        _initializing = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _cameraError = 'Could not initialize camera: ${e.toString()}';
          _initializing = false;
        });
      }
    }
  }

  Future<void> _takePicture() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    try {
      final xFile = await controller.takePicture();
      if (mounted) {
        setState(() {
          _capturedFile = File(xFile.path);
          _extractionError = null;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to capture photo: ${e.toString()}'),
            backgroundColor: AppColors.errorRed,
          ),
        );
      }
    }
  }

  Future<void> _retake() async {
    final fileToDelete = _capturedFile;
    setState(() {
      _capturedFile = null;
      _extractionError = null;
    });
    if (fileToDelete != null) {
      await widget.faceVerificationService.clearTemporaryFiles([fileToDelete]);
    }
  }

  Future<void> _confirm() async {
    final captured = _capturedFile;
    if (captured == null || _extracting) return;

    setState(() {
      _extracting = true;
      _extractionError = null;
    });

    final result = await widget.faceVerificationService.extractIdFace(captured);
    if (!mounted) {
      if (result.success) {
        await widget.faceVerificationService
            .clearTemporaryFiles([result.croppedFaceFile]);
      }
      return;
    }

    if (result.success) {
      _capturedFile = null;
      Navigator.of(context).pop(result);
      return;
    }

    setState(() {
      _extracting = false;
      _capturedFile = null;
      _extractionError = result.errorMessage ??
          'Could not locate a clear face on the ID photo. Please retake.';
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      if (controller != null && controller.value.isInitialized) {
        _controller = null;
        controller.dispose();
      }
    } else if (state == AppLifecycleState.resumed && _capturedFile == null) {
      _initCamera();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    if (_capturedFile != null) {
      widget.faceVerificationService.clearTemporaryFiles([_capturedFile]);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inReview = _capturedFile != null;

    return Scaffold(
      backgroundColor: AppColors.screenBg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: RegistrationNavHeader(
                title: 'Identity verification',
                currentStep: 5,
                onBack: () => Navigator.of(context).pop(null),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 8),
                    Text('ID FACE CAPTURE', style: AppTypography.stepTag),
                    const SizedBox(height: 10),
                    Text(
                      inReview ? 'Review ID photo' : 'Capture ID photo',
                      style: AppTypography.screenHeadline,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      inReview
                          ? 'Confirm the person\'s face on your ID is sharp and unobstructed before saving.'
                          : 'Position your ID so the person\'s face photo is clearly visible inside the frame.',
                      style: AppTypography.bodyMedium,
                    ),
                    const SizedBox(height: 18),
                    if (_extractionError != null) ...[
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.errorBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.errorRed.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              size: 18,
                              color: AppColors.errorRed,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _extractionError!,
                                style: AppTypography.errorText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    AspectRatio(
                      aspectRatio: 1,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          color: AppColors.brandDarkGreen,
                          child: _buildViewport(),
                        ),
                      ),
                    ),
                    if (inReview) ...[
                      const SizedBox(height: 18),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.cardBorder),
                        ),
                        child: const Column(
                          children: [
                            _CheckItem(
                              'The person\'s face on the ID is clearly visible',
                            ),
                            SizedBox(height: 10),
                            _CheckItem(
                              'No glare covers the eyes, nose, or mouth',
                            ),
                            SizedBox(height: 10),
                            _CheckItem(
                              'Only the ID face photo is kept temporarily on-device',
                            ),
                          ],
                        ),
                      ),
                    ] else ...[
                      const SizedBox(height: 10),
                      Center(
                        child: Text(
                          'Focus closely on the face portrait printed on your ID.',
                          style: AppTypography.helperText,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (inReview) ...[
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 54,
                            child: OutlinedButton(
                              key: const Key('id_face_retake_button'),
                              onPressed: _extracting ? null : _retake,
                              style: OutlinedButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: AppColors.brandDarkGreen,
                                side: const BorderSide(
                                  color: AppColors.cardBorder,
                                  width: 1.0,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              child: Text(
                                'Retake',
                                style: AppTypography.buttonText.copyWith(
                                  color: AppColors.brandDarkGreen,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: PrimaryButton(
                            key: const Key('id_face_confirm_button'),
                            label: _extracting
                                ? 'Extracting Face...'
                                : 'Confirm',
                            isLoading: _extracting,
                            onPressed: _confirm,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'No ID text is scanned. Stored temporarily on-device only.',
                      style: AppTypography.helperText,
                      textAlign: TextAlign.center,
                    ),
                  ] else ...[
                    PrimaryButton(
                      key: const Key('id_face_take_picture_button'),
                      label: 'Take Picture',
                      isEnabled: !_initializing && _cameraError == null,
                      onPressed: _takePicture,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Capturing an ID photo prepares your reference face for verification.',
                      style: AppTypography.helperText,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildViewport() {
    if (_cameraError != null) {
      return _CameraErrorOverlay(
        message: _cameraError!,
        onRetry: _initCamera,
      );
    }

    if (_capturedFile != null) {
      return Stack(
        fit: StackFit.expand,
        children: [
          Image.file(_capturedFile!, fit: BoxFit.cover),
          if (_extracting)
            Container(
              color: Colors.black45,
              child: const Center(
                child: CircularProgressIndicator(color: AppColors.brandLime),
              ),
            ),
        ],
      );
    }

    if (_initializing) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.brandLime),
      );
    }

    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return _CameraErrorOverlay(
        message: 'Camera unavailable.',
        onRetry: _initCamera,
      );
    }

    final previewSize = controller.value.previewSize;
    return Stack(
      children: [
        Positioned.fill(
          child: previewSize != null
              ? FittedBox(
                  fit: BoxFit.cover,
                  clipBehavior: Clip.hardEdge,
                  child: SizedBox(
                    width: previewSize.height,
                    height: previewSize.width,
                    child: CameraPreview(controller),
                  ),
                )
              : CameraPreview(controller),
        ),
        Center(
          child: Container(
            width: 170,
            height: 215,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(90),
              border: Border.all(
                color: AppColors.brandLime,
                width: 2.5,
              ),
            ),
          ),
        ),
        Positioned(
          bottom: 14,
          left: 16,
          right: 16,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.brandDarkGreen.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Align ID face photo inside oval',
                style: AppTypography.badgeText.copyWith(color: Colors.white),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CheckItem extends StatelessWidget {
  final String label;
  const _CheckItem(this.label);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(
          Icons.check_rounded,
          size: 16,
          color: AppColors.brandDarkGreen,
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(label, style: AppTypography.bodySmall)),
      ],
    );
  }
}

class _CameraErrorOverlay extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _CameraErrorOverlay({
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.camera_alt_outlined,
            color: Colors.white54,
            size: 48,
          ),
          const SizedBox(height: 14),
          Text(
            message,
            style: AppTypography.bodySmall.copyWith(color: Colors.white70),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              GestureDetector(
                onTap: onRetry,
                child: Text(
                  'Retry',
                  style: AppTypography.linkText.copyWith(color: Colors.white),
                ),
              ),
              const SizedBox(width: 20),
              GestureDetector(
                onTap: () => openAppSettings(),
                child: Text(
                  'Open Settings',
                  style: AppTypography.linkText.copyWith(
                    color: AppColors.brandLime,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
