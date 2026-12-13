import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../models/face_verification_models.dart';
import '../../models/local_account.dart';
import '../../services/account_repository.dart';
import '../../services/face_verification_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/registration_nav_header.dart';
import 'id_face_capture_screen.dart';
import 'live_face_verification_screen.dart';

typedef IdPhotoCaptureLauncher = Future<IdFaceCaptureResult?> Function(
  BuildContext context,
  FaceVerificationService service,
);

typedef LiveFaceVerificationLauncher = Future<FaceVerificationResult?> Function(
  BuildContext context,
  IdFaceCaptureResult idFace,
  FaceVerificationService service,
);

/// Face Verification Screen (Figma node 5-12040)
class FaceVerificationScreen extends StatefulWidget {
  final LocalAccount account;
  final VoidCallback onSkip;
  final VoidCallback? onVerified;
  final VoidCallback? onBack;
  final FaceVerificationService? faceVerificationService;
  final AccountRepository? accountRepository;
  final IdPhotoCaptureLauncher? idPhotoCaptureLauncher;
  final LiveFaceVerificationLauncher? liveFaceVerificationLauncher;

  const FaceVerificationScreen({
    super.key,
    required this.account,
    required this.onSkip,
    this.onVerified,
    this.onBack,
    this.faceVerificationService,
    this.accountRepository,
    this.idPhotoCaptureLauncher,
    this.liveFaceVerificationLauncher,
  });

  @override
  State<FaceVerificationScreen> createState() => _FaceVerificationScreenState();
}

class _FaceVerificationScreenState extends State<FaceVerificationScreen> {
  late final FaceVerificationService _service;
  late final bool _ownsService;

  IdFaceCaptureResult? _capturedIdFace;
  FaceVerificationResult? _verificationResult;
  String? _warningMessage;

  @override
  void initState() {
    super.initState();
    _ownsService = widget.faceVerificationService == null;
    _service =
        widget.faceVerificationService ?? MlKitFaceVerificationService();
  }

  @override
  void dispose() {
    final tempFile = _capturedIdFace?.croppedFaceFile;
    if (tempFile != null) {
      _service.clearTemporaryFiles([tempFile]);
    }
    if (_ownsService) {
      _service.dispose();
    }
    super.dispose();
  }

  Future<void> _handleCaptureIdPhoto() async {
    final launcher = widget.idPhotoCaptureLauncher ??
        (ctx, service) => Navigator.of(ctx).push<IdFaceCaptureResult>(
              MaterialPageRoute(
                builder: (_) => IdFaceCaptureScreen(
                  faceVerificationService: service,
                ),
              ),
            );

    final result = await launcher(context, _service);
    if (!mounted || result == null) return;

    if (!result.success) {
      if (result.croppedFaceFile != null) {
        await _service.clearTemporaryFiles([result.croppedFaceFile]);
      }
      if (!mounted) return;
      if (result.errorMessage != null) {
        setState(() {
          _warningMessage = result.errorMessage;
        });
      }
      return;
    }

    final previousFile = _capturedIdFace?.croppedFaceFile;
    if (previousFile != null &&
        previousFile.path != result.croppedFaceFile?.path) {
      await _service.clearTemporaryFiles([previousFile]);
    }

    if (!mounted) return;
    setState(() {
      _capturedIdFace = result;
      _verificationResult = null;
      _warningMessage = null;
    });
  }

  Future<void> _handleStartFaceVerification() async {
    final idFace = _capturedIdFace;
    if (idFace == null || !idFace.success || idFace.signature == null) {
      const prompt =
          'Please capture your ID photo first before starting face verification.';
      setState(() {
        _warningMessage = prompt;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(prompt),
            backgroundColor: AppColors.errorRed,
          ),
        );
      return;
    }

    setState(() {
      _warningMessage = null;
    });

    final launcher = widget.liveFaceVerificationLauncher ??
        (ctx, capturedId, service) =>
            Navigator.of(ctx).push<FaceVerificationResult>(
              MaterialPageRoute(
                builder: (_) => LiveFaceVerificationScreen(
                  idFace: capturedId,
                  faceVerificationService: service,
                ),
              ),
            );

    final result = await launcher(context, idFace, _service);
    if (!mounted || result == null) return;

    if (result.isMatch) {
      await widget.accountRepository?.markFaceVerified(widget.account.id);
      if (!mounted) return;
    }

    setState(() {
      _verificationResult = result;
      _warningMessage = null;
    });
  }

  Future<void> _handleSkip() async {
    await _cleanupCapturedFile();
    if (!mounted) return;
    widget.onSkip();
  }

  Future<void> _handleContinueAfterVerify() async {
    await _cleanupCapturedFile();
    if (!mounted) return;
    (widget.onVerified ?? widget.onSkip)();
  }

  Future<void> _cleanupCapturedFile() async {
    final file = _capturedIdFace?.croppedFaceFile;
    if (file != null) {
      await _service.clearTemporaryFiles([file]);
    }
    if (mounted) {
      setState(() {
        _capturedIdFace = null;
        _verificationResult = null;
        _warningMessage = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasIdPhoto = _capturedIdFace != null && _capturedIdFace!.success;
    final isVerified = _verificationResult?.isMatch == true;

    return Scaffold(
      backgroundColor: AppColors.screenBg,
      body: SafeArea(
        child: Column(
          children: [
            // Navigation Header & Step 5 of 6 Progress
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: RegistrationNavHeader(
                title: 'Create your account',
                currentStep: 5,
                onBack: widget.onBack,
              ),
            ),
            const SizedBox(height: 12),

            // Scrollable Content Body
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 8),

                    Text(
                      'OPTIONAL / VERIFY NOW OR LATER',
                      style: AppTypography.stepTag,
                    ),
                    const SizedBox(height: 10),

                    Text(
                      'Verify Your Identity',
                      style: AppTypography.screenHeadline,
                    ),
                    const SizedBox(height: 10),

                    Text(
                      'First capture the face photo printed on your ID, then scan your live face to compare them on-device. You can also skip this step and verify later.',
                      style: AppTypography.bodyMedium,
                    ),
                    const SizedBox(height: 20),

                    Text(
                      hasIdPhoto
                          ? 'ID photo captured. Start face verification when ready.'
                          : 'Capture your ID photo first, then scan your face.',
                      style: AppTypography.inputLabel.copyWith(
                        color: AppColors.brandDarkGreen,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Preview Card (SVG placeholder or captured temporary ID face)
                    _buildPreviewCard(hasIdPhoto: hasIdPhoto),

                    if (_warningMessage != null) ...[
                      const SizedBox(height: 14),
                      _StatusBanner(
                        key: const Key('face_verification_warning_banner'),
                        isSuccess: false,
                        title: 'ID Photo Required',
                        message: _warningMessage!,
                      ),
                    ],

                    if (_verificationResult != null) ...[
                      const SizedBox(height: 14),
                      _StatusBanner(
                        key: const Key('face_verification_result_banner'),
                        isSuccess: _verificationResult!.isMatch,
                        title:
                            '${_verificationResult!.statusLabel} · ${_verificationResult!.similarityPercent}%',
                        message: _verificationResult!.message,
                      ),
                    ],

                    const SizedBox(height: 14),

                    // On-device privacy disclaimer
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.badgeBg,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        'Your ID face photo and live selfie are processed locally on your device, stored only temporarily during verification, and never uploaded.',
                        style: AppTypography.helperText,
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),

            // Bottom Action Dock
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: OutlinedButton.icon(
                      key: const Key('capture_id_photo_button'),
                      onPressed: _handleCaptureIdPhoto,
                      icon: Icon(
                        hasIdPhoto
                            ? Icons.refresh_rounded
                            : Icons.badge_outlined,
                        size: 20,
                      ),
                      label: Text(
                        hasIdPhoto ? 'Retake ID Photo' : 'Capture ID Photo',
                        style: AppTypography.buttonText.copyWith(
                          color: AppColors.brandDarkGreen,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: AppColors.badgeBg,
                        foregroundColor: AppColors.brandDarkGreen,
                        side: const BorderSide(
                          color: AppColors.brandDarkGreen,
                          width: 1.2,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (isVerified)
                    PrimaryButton(
                      key: const Key('face_verification_continue_button'),
                      label: 'Continue',
                      onPressed: _handleContinueAfterVerify,
                    )
                  else
                    PrimaryButton(
                      key: const Key('start_face_verification_button'),
                      label: 'Start Face Verification',
                      onPressed: _handleStartFaceVerification,
                    ),
                  const SizedBox(height: 10),

                  // Functional Skip Button
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: OutlinedButton(
                      key: const Key('skip_face_verification_button'),
                      onPressed: _handleSkip,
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
                        'Skip for Now',
                        style: AppTypography.buttonText.copyWith(
                          color: AppColors.brandDarkGreen,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreviewCard({required bool hasIdPhoto}) {
    final croppedFile = _capturedIdFace?.croppedFaceFile;
    final hasValidFile =
        hasIdPhoto && croppedFile != null && croppedFile.existsSync();

    String badgeLabel = 'FACE VERIFICATION';
    Color badgeBg = AppColors.brandDarkGreen;
    if (_verificationResult != null) {
      if (_verificationResult!.isMatch) {
        badgeLabel = 'IDENTITY VERIFIED';
        badgeBg = AppColors.brandDarkGreen;
      } else {
        badgeLabel = 'NOT MATCHED';
        badgeBg = AppColors.errorRed;
      }
    } else if (hasIdPhoto) {
      badgeLabel = 'ID PHOTO CAPTURED';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.badgeBg,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AspectRatio(
              aspectRatio: 240 / 260,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: hasIdPhoto
                    ? (hasValidFile
                        ? Image.file(
                            croppedFile,
                            key: ValueKey(croppedFile.path),
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => _capturedFallback(),
                          )
                        : _capturedFallback())
                    : SvgPicture.asset(
                        'assets/svg/face_verification_preview.svg',
                        fit: BoxFit.cover,
                      ),
              ),
            ),
          ),
          Positioned(
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 6,
              ),
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                badgeLabel,
                style: AppTypography.badgeText.copyWith(
                  color: Colors.white,
                  letterSpacing: 0.6,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _capturedFallback() {
    return Container(
      color: AppColors.sageGreen,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.portrait_rounded,
              size: 56,
              color: AppColors.brandDarkGreen,
            ),
            const SizedBox(height: 8),
            Text(
              'ID Face Ready',
              style: AppTypography.inputLabel.copyWith(
                color: AppColors.brandDarkGreen,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  final bool isSuccess;
  final String title;
  final String message;

  const _StatusBanner({
    super.key,
    required this.isSuccess,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = isSuccess ? AppColors.badgeBg : AppColors.errorBg;
    final accentColor =
        isSuccess ? AppColors.brandDarkGreen : AppColors.errorRed;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accentColor.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isSuccess
                ? Icons.verified_user_outlined
                : Icons.error_outline_rounded,
            size: 20,
            color: accentColor,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.inputLabel.copyWith(
                    color: accentColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: isSuccess
                      ? AppTypography.bodySmall
                      : AppTypography.errorText,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
