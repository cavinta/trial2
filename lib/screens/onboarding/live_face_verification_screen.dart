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

/// Opens the front-facing camera, captures the user's live face, and runs
/// on-device facial comparison against the previously captured ID face.
class LiveFaceVerificationScreen extends StatefulWidget {
  final IdFaceCaptureResult idFace;
  final FaceVerificationService faceVerificationService;

  const LiveFaceVerificationScreen({
    super.key,
    required this.idFace,
    required this.faceVerificationService,
  });

  @override
  State<LiveFaceVerificationScreen> createState() =>
      _LiveFaceVerificationScreenState();
}

class _LiveFaceVerificationScreenState extends State<LiveFaceVerificationScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  bool _initializing = true;
  bool _verifying = false;
  String? _cameraError;
  String? _verificationError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initFrontCamera();
  }

  Future<void> _initFrontCamera() async {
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
              'Camera permission is required for live face verification. '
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
            _cameraError = 'No front-facing camera found on this device.';
            _initializing = false;
          });
        }
        return;
      }

      final frontCamera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );

      final previous = _controller;
      _controller = null;
      await previous?.dispose();

      final controller = CameraController(
        frontCamera,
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
          _cameraError = 'Could not initialize front camera: ${e.toString()}';
          _initializing = false;
        });
      }
    }
  }

  Future<void> _captureAndVerify() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized || _verifying) {
      return;
    }

    setState(() {
      _verifying = true;
      _verificationError = null;
    });

    try {
      final xFile = await controller.takePicture();
      final liveFile = File(xFile.path);

      final result = await widget.faceVerificationService.verifyLiveFace(
        idFace: widget.idFace,
        liveSelfieImage: liveFile,
      );

      if (!mounted) return;

      if (result.errorMessage != null) {
        setState(() {
          _verifying = false;
          _verificationError = result.errorMessage;
        });
        return;
      }

      Navigator.of(context).pop(result);
    } catch (e) {
      if (mounted) {
        setState(() {
          _verifying = false;
          _verificationError =
              'Could not capture live face photo: ${e.toString()}';
        });
      }
    }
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
    } else if (state == AppLifecycleState.resumed) {
      _initFrontCamera();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final idFile = widget.idFace.croppedFaceFile;
    final hasIdThumbnail = idFile != null && idFile.existsSync();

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
                    Text('LIVE FACE SCAN', style: AppTypography.stepTag),
                    const SizedBox(height: 10),
                    Text(
                      'Look at the camera',
                      style: AppTypography.screenHeadline,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Center your face inside the frame and keep a neutral expression while we compare it with your ID photo.',
                      style: AppTypography.bodyMedium,
                    ),
                    const SizedBox(height: 16),
                    if (_verificationError != null) ...[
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
                                _verificationError!,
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
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.badgeBg,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          if (hasIdThumbnail)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.file(
                                idFile,
                                width: 42,
                                height: 42,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const Icon(
                                  Icons.badge_outlined,
                                  color: AppColors.brandDarkGreen,
                                ),
                              ),
                            )
                          else
                            const Icon(
                              Icons.badge_outlined,
                              color: AppColors.brandDarkGreen,
                            ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Comparing your live selfie against the captured ID face photo on-device.',
                              style: AppTypography.helperText,
                            ),
                          ),
                        ],
                      ),
                    ),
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
                  PrimaryButton(
                    key: const Key('live_face_capture_button'),
                    label: _verifying
                        ? 'Comparing Faces...'
                        : 'Scan & Verify Face',
                    isEnabled: !_initializing && _cameraError == null,
                    isLoading: _verifying,
                    onPressed: _captureAndVerify,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Processed locally on your device · not uploaded to external servers.',
                    style: AppTypography.helperText,
                    textAlign: TextAlign.center,
                  ),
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
      return _FrontCameraErrorOverlay(
        message: _cameraError!,
        onRetry: _initFrontCamera,
      );
    }

    if (_initializing) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.brandLime),
      );
    }

    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return _FrontCameraErrorOverlay(
        message: 'Front camera unavailable.',
        onRetry: _initFrontCamera,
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
            width: 190,
            height: 235,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(110),
              border: Border.all(
                color: AppColors.brandLime,
                width: 2.5,
              ),
            ),
          ),
        ),
        if (_verifying)
          Container(
            color: Colors.black45,
            child: const Center(
              child: CircularProgressIndicator(color: AppColors.brandLime),
            ),
          ),
      ],
    );
  }
}

class _FrontCameraErrorOverlay extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _FrontCameraErrorOverlay({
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
            Icons.camera_front_outlined,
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
