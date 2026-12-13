import 'dart:io';
import 'package:flutter/material.dart';
import '../../models/extracted_id_data.dart';
import '../../services/document_picker_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/registration_nav_header.dart';
import 'document_capture_screen.dart';
import 'document_processing_screen.dart';

/// ID Autofill Selection Screen (Figma node 5-12020)
class IdSelectionScreen extends StatefulWidget {
  final VoidCallback? onBack;
  final ValueChanged<ExtractedIdData> onAutofillComplete;

  const IdSelectionScreen({
    super.key,
    this.onBack,
    required this.onAutofillComplete,
  });

  @override
  State<IdSelectionScreen> createState() => _IdSelectionScreenState();
}

class _IdSelectionScreenState extends State<IdSelectionScreen> {
  bool _isPickingGallery = false;

  Future<void> _openGallery() async {
    setState(() => _isPickingGallery = true);
    final file = await DocumentPickerService.instance.pickFromGallery();
    if (!mounted) return;
    setState(() => _isPickingGallery = false);

    if (file == null) return;
    await _showReviewThenProcess(file);
  }

  Future<void> _openCamera() async {
    if (!mounted) return;
    final File? captured = await Navigator.of(context).push<File>(
      MaterialPageRoute(
        builder: (_) => const DocumentCaptureScreen(),
      ),
    );
    if (captured == null || !mounted) return;
    await _processDocument(captured);
  }

  Future<void> _showReviewThenProcess(File imageFile) async {
    if (!mounted) return;
    final confirmed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _DocumentReviewScreen(imageFile: imageFile),
      ),
    );
    if (confirmed == true && mounted) {
      await _processDocument(imageFile);
    }
  }

  Future<void> _processDocument(File imageFile) async {
    if (!mounted) return;
    final result = await Navigator.of(context).push<ExtractedIdData>(
      MaterialPageRoute(
        builder: (_) => DocumentProcessingScreen(
          imageFile: imageFile,
        ),
      ),
    );
    if (result != null && mounted) {
      widget.onAutofillComplete(result);
    }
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
                onBack: widget.onBack,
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
                    Text('Scan your ID', style: AppTypography.screenHeadline),
                    const SizedBox(height: 8),
                    Text(
                      'Scan your valid ID to automatically fill in your personal information.',
                      style: AppTypography.bodyMedium,
                    ),
                    const SizedBox(height: 20),

                    // Simulated camera preview card
                    _SimulatedCameraCard(),
                    const SizedBox(height: 10),
                    Center(
                      child: Text(
                        'Align all four corners. Avoid glare.',
                        style: AppTypography.helperText,
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: OutlinedButton(
                      onPressed: _isPickingGallery ? null : _openGallery,
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppColors.brandDarkGreen,
                        side: const BorderSide(color: AppColors.cardBorder),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: _isPickingGallery
                          ? const SizedBox(
                              width: 20, height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.brandDarkGreen,
                              ),
                            )
                          : Text(
                              'Upload from Gallery',
                              style: AppTypography.buttonText.copyWith(
                                color: AppColors.brandDarkGreen,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  PrimaryButton(
                    label: 'Capture Document',
                    onPressed: _openCamera,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Autofill only · this does not verify your identity.',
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
}

// ─── Simulated Camera Card ───────────────────────────────────────────────────

class _SimulatedCameraCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 220,
      decoration: BoxDecoration(
        color: AppColors.brandDarkGreen,
        borderRadius: BorderRadius.circular(20),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // Demo ID inside the camera frame
          Positioned(
            left: 24, right: 24, top: 24, bottom: 32,
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.badgeBg,
                borderRadius: BorderRadius.circular(10),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('RIDEWISE / DEMO ID',
                          style: AppTypography.badgeText.copyWith(fontSize: 7)),
                      Text('SAMPLE',
                          style: AppTypography.badgeText
                              .copyWith(fontSize: 7, color: AppColors.textMuted)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 36, height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.sageGreen,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Icon(Icons.person,
                            size: 26, color: AppColors.brandDarkGreen),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('ALEX MORGAN',
                                style: AppTypography.cardTitle.copyWith(
                                    fontSize: 11, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 4),
                            Text('DATE OF BIRTH',
                                style: AppTypography.badgeText.copyWith(fontSize: 6)),
                            Text('15 JUN 1997',
                                style: AppTypography.bodySmall.copyWith(fontSize: 9)),
                            const SizedBox(height: 4),
                            Text('DOCUMENT NO.',
                                style: AppTypography.badgeText.copyWith(fontSize: 6)),
                            Text('RW-2048-DEMO',
                                style: AppTypography.bodySmall.copyWith(fontSize: 9)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          // Scan line
          const Positioned(
            left: 24, right: 24, top: 112,
            child: SizedBox(
              height: 2,
              child: ColoredBox(color: AppColors.brandLime),
            ),
          ),
          // Corner guides
          ..._buildCorners(),
          // Label
          Positioned(
            bottom: 8, left: 0, right: 0,
            child: Center(
              child: Text(
                'SIMULATED CAMERA',
                style: AppTypography.badgeText.copyWith(
                  color: Colors.white.withValues(alpha: 0.6),
                  letterSpacing: 0.8,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static List<Widget> _buildCorners() {
    const len = 20.0;
    const thick = 2.5;
    const m = 24.0;
    const c = AppColors.brandLime;
    return [
      Positioned(left: m, top: m, child: Container(width: len, height: thick, color: c)),
      Positioned(left: m, top: m, child: Container(width: thick, height: len, color: c)),
      Positioned(right: m, top: m, child: Container(width: len, height: thick, color: c)),
      Positioned(right: m, top: m, child: Container(width: thick, height: len, color: c)),
      Positioned(left: m, bottom: m, child: Container(width: len, height: thick, color: c)),
      Positioned(left: m, bottom: m, child: Container(width: thick, height: len, color: c)),
      Positioned(right: m, bottom: m, child: Container(width: len, height: thick, color: c)),
      Positioned(right: m, bottom: m, child: Container(width: thick, height: len, color: c)),
    ];
  }
}

// ─── Review Screen ───────────────────────────────────────────────────────────

class _DocumentReviewScreen extends StatelessWidget {
  final File imageFile;
  const _DocumentReviewScreen({required this.imageFile});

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
                onBack: () => Navigator.of(context).pop(false),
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
                    Text('Review your capture',
                        style: AppTypography.screenHeadline),
                    const SizedBox(height: 8),
                    Text(
                      'Check that your ID details are readable before extracting your information.',
                      style: AppTypography.bodyMedium,
                    ),
                    const SizedBox(height: 22),
                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: AppColors.badgeBg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      padding: const EdgeInsets.all(16),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.file(imageFile, fit: BoxFit.contain),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 14),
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
                    const SizedBox(height: 20),
                    Center(
                      child: GestureDetector(
                        onTap: () => Navigator.of(context).pop(false),
                        child: Text('Retake photo',
                            style: AppTypography.linkText),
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
                    label: 'Confirm Document',
                    onPressed: () => Navigator.of(context).pop(true),
                  ),
                  const SizedBox(height: 10),
                  Text('Only use a document that belongs to you.',
                      style: AppTypography.helperText,
                      textAlign: TextAlign.center),
                ],
              ),
            ),
          ],
        ),
      ),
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
        const Icon(Icons.check_rounded,
            size: 16, color: AppColors.brandDarkGreen),
        const SizedBox(width: 10),
        Expanded(child: Text(label, style: AppTypography.bodySmall)),
      ],
    );
  }
}
