import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../models/id_document_type.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/registration_nav_header.dart';

/// Camera Capture Screen (Figma node 5-12025)
/// Shows live camera preview in a square viewport, Take Picture,
/// Retake Photo, and Confirm Document controls.
class DocumentCaptureScreen extends StatefulWidget {
  final IdDocumentType? idType;

  const DocumentCaptureScreen({super.key, this.idType});

  @override
  State<DocumentCaptureScreen> createState() => _DocumentCaptureScreenState();
}

class _DocumentCaptureScreenState extends State<DocumentCaptureScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  List<CameraDescription>? _cameras;
  File? _capturedFile;
  bool _initializing = true;
  String? _permissionError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initCamera();
  }

  Future<void> _initCamera() async {
    final status = await Permission.camera.request();
    if (!status.isGranted) {
      if (mounted) {
        setState(() {
          _permissionError =
              'Camera permission is required to scan your ID. '
              'Please enable it in your device settings.';
          _initializing = false;
        });
      }
      return;
    }

    try {
      _cameras = await availableCameras();
      if (_cameras == null || _cameras!.isEmpty) {
        if (mounted) {
          setState(() {
            _permissionError = 'No camera found on this device.';
            _initializing = false;
          });
        }
        return;
      }

      final backCamera = _cameras!.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => _cameras!.first,
      );

      _controller = CameraController(
        backCamera,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );

      await _controller!.initialize();

      if (mounted) {
        setState(() {
          _initializing = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _permissionError = 'Could not initialize camera: ${e.toString()}';
          _initializing = false;
        });
      }
    }
  }

  Future<void> _takePicture() async {
    if (_controller == null || !_controller!.value.isInitialized) return;
    try {
      final xFile = await _controller!.takePicture();
      if (mounted) {
        setState(() {
          _capturedFile = File(xFile.path);
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to capture: ${e.toString()}'),
            backgroundColor: AppColors.errorRed,
          ),
        );
      }
    }
  }

  void _retake() {
    setState(() {
      _capturedFile = null;
    });
  }

  void _confirm() {
    if (_capturedFile == null) return;
    Navigator.of(context).pop(_capturedFile);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_controller == null || !_controller!.value.isInitialized) return;
    if (state == AppLifecycleState.inactive) {
      _controller?.dispose();
    } else if (state == AppLifecycleState.resumed) {
      _initCamera();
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
    return Scaffold(
      backgroundColor: AppColors.screenBg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: RegistrationNavHeader(
                title: 'ID autofill',
                currentStep: 2,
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
                    Text('OPTIONAL / ID AUTOFILL', style: AppTypography.stepTag),
                    const SizedBox(height: 10),
                    Text(
                      _capturedFile != null
                          ? 'Review your capture'
                          : 'Scan your ID',
                      style: AppTypography.screenHeadline,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _capturedFile != null
                          ? 'Check that your ID details are readable before extracting your information.'
                          : widget.idType != null
                              ? 'Position your ${widget.idType!.shortName} inside the frame.'
                              : 'Position your ID inside the frame.',
                      style: AppTypography.bodyMedium,
                    ),
                    const SizedBox(height: 20),

                    // Square document viewport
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

                    if (_capturedFile != null) ...[
                      const SizedBox(height: 20),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.cardBorder),
                        ),
                        child: Column(
                          children: [
                            _CheckItem('All four corners are visible'),
                            const SizedBox(height: 10),
                            _CheckItem('Photo and text are readable'),
                            const SizedBox(height: 10),
                            _CheckItem('No glare or blur detected'),
                          ],
                        ),
                      ),
                    ] else ...[
                      const SizedBox(height: 10),
                      Center(
                        child: Text(
                          'Align all four corners. Avoid glare.',
                          style: AppTypography.helperText,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),

            // Action dock
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_capturedFile != null) ...[
                    // Retake Photo link
                    Center(
                      child: GestureDetector(
                        onTap: _retake,
                        child: Text('Retake photo', style: AppTypography.linkText),
                      ),
                    ),
                    const SizedBox(height: 14),
                    PrimaryButton(
                      label: 'Confirm Document',
                      onPressed: _confirm,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Only use a document that belongs to you.',
                      style: AppTypography.helperText,
                      textAlign: TextAlign.center,
                    ),
                  ] else ...[
                    PrimaryButton(
                      label: 'Take Picture',
                      isEnabled: !_initializing && _permissionError == null,
                      onPressed: _takePicture,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Autofill only · this does not verify your identity.',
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
    if (_permissionError != null) {
      return _ErrorOverlay(message: _permissionError!);
    }

    if (_capturedFile != null) {
      return Image.file(_capturedFile!, fit: BoxFit.cover);
    }

    if (_initializing) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.brandLime),
      );
    }

    if (_controller == null || !_controller!.value.isInitialized) {
      return _ErrorOverlay(message: 'Camera unavailable.');
    }

    return Stack(
      children: [
        Positioned.fill(
          child: CameraPreview(_controller!),
        ),
        // Corner guides
        ..._cornerGuides(),
      ],
    );
  }

  List<Widget> _cornerGuides() {
    const len = 24.0;
    const thick = 3.0;
    const margin = 20.0;
    const color = AppColors.brandLime;

    return [
      Positioned(left: margin, top: margin,
          child: Container(width: len, height: thick, color: color)),
      Positioned(left: margin, top: margin,
          child: Container(width: thick, height: len, color: color)),
      Positioned(right: margin, top: margin,
          child: Container(width: len, height: thick, color: color)),
      Positioned(right: margin, top: margin,
          child: Container(width: thick, height: len, color: color)),
      Positioned(left: margin, bottom: margin,
          child: Container(width: len, height: thick, color: color)),
      Positioned(left: margin, bottom: margin,
          child: Container(width: thick, height: len, color: color)),
      Positioned(right: margin, bottom: margin,
          child: Container(width: len, height: thick, color: color)),
      Positioned(right: margin, bottom: margin,
          child: Container(width: thick, height: len, color: color)),
    ];
  }
}

class _CheckItem extends StatelessWidget {
  final String label;
  const _CheckItem(this.label);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.check_rounded, size: 16, color: AppColors.brandDarkGreen),
        const SizedBox(width: 10),
        Expanded(child: Text(label, style: AppTypography.bodySmall)),
      ],
    );
  }
}

class _ErrorOverlay extends StatelessWidget {
  final String message;
  const _ErrorOverlay({required this.message});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.camera_alt_outlined, color: Colors.white54, size: 48),
          const SizedBox(height: 14),
          Text(
            message,
            style: AppTypography.bodySmall.copyWith(color: Colors.white70),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: () => openAppSettings(),
            child: Text(
              'Open Settings',
              style: AppTypography.linkText.copyWith(color: AppColors.brandLime),
            ),
          ),
        ],
      ),
    );
  }
}
