import 'dart:io';
import 'package:flutter/material.dart';
import '../../models/extracted_id_data.dart';
import '../../models/id_document_type.dart';
import '../../services/ocr_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../widgets/registration_nav_header.dart';

/// Document Processing Screen (Figma node 5-12030)
/// Shows the captured ID image, a real progress bar tied to the ML Kit
/// OCR Future, and a status label. Navigates back with the result once
/// processing reaches 100%.
class DocumentProcessingScreen extends StatefulWidget {
  final File imageFile;
  final IdDocumentType? idType;

  const DocumentProcessingScreen({
    super.key,
    required this.imageFile,
    this.idType,
  });

  @override
  State<DocumentProcessingScreen> createState() =>
      _DocumentProcessingScreenState();
}

class _DocumentProcessingScreenState extends State<DocumentProcessingScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _progressController;

  _ProcessingPhase _phase = _ProcessingPhase.preprocessing;
  double _progress = 0;
  String _statusLabel = 'Preparing image...';
  String _percentLabel = '0%';
  bool _done = false;
  bool _failed = false;
  String? _failureMessage;
  ExtractedIdData? _result;

  @override
  void initState() {
    super.initState();
    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _startProcessing();
  }

  @override
  void dispose() {
    _progressController.dispose();
    super.dispose();
  }

  Future<void> _startProcessing() async {
    // Phase 1: preprocessing (0 → 25%)
    await _animateTo(0.25, label: 'Preprocessing image...', phase: _ProcessingPhase.preprocessing);

    // Phase 2: OCR (25 → 80%) — real ML Kit call
    _setPhase(_ProcessingPhase.reading, 'Extracting personal details');
    final future = OcrService.instance.processId(
      imageFile: widget.imageFile,
      idType: widget.idType,
    );

    // Drive progress from 25% to 80% while OCR runs
    await _animateTo(0.80, label: 'Extracting personal details', phase: _ProcessingPhase.reading, durationMs: 2200);

    final extracted = await future;

    if (!extracted.wasSuccessful) {
      if (mounted) {
        setState(() {
          _failed = true;
          _failureMessage = extracted.errorMessage;
          _statusLabel = 'Processing failed';
        });
      }
      return;
    }

    _result = extracted;

    // Phase 3: analysis (80 → 100%)
    await _animateTo(1.0, label: 'Finalising results...', phase: _ProcessingPhase.finishing);

    // Brief pause so the user sees 100%
    await Future.delayed(const Duration(milliseconds: 500));

    if (mounted) {
      setState(() {
        _done = true;
        _statusLabel = 'Complete';
      });
    }

    await Future.delayed(const Duration(milliseconds: 400));
    if (mounted) {
      Navigator.of(context).pop(_result);
    }
  }

  Future<void> _animateTo(
    double target, {
    required String label,
    required _ProcessingPhase phase,
    int durationMs = 600,
  }) async {
    if (!mounted) return;
    final from = _progress;
    final diff = target - from;
    final steps = 30;
    final stepDuration = durationMs ~/ steps;

    for (int i = 0; i <= steps; i++) {
      if (!mounted) return;
      final v = from + diff * (i / steps);
      setState(() {
        _progress = v;
        _phase = phase;
        _statusLabel = label;
        _percentLabel = '${(v * 100).round()}%';
      });
      await Future.delayed(Duration(milliseconds: stepDuration));
    }
  }

  void _setPhase(_ProcessingPhase phase, String label) {
    if (!mounted) return;
    setState(() {
      _phase = phase;
      _statusLabel = label;
    });
  }

  void _retryOrGoBack() {
    Navigator.of(context).pop(null);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _failed || _done,
      onPopInvokedWithResult: (didPop, result) {},
      child: Scaffold(
        backgroundColor: AppColors.screenBg,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: RegistrationNavHeader(
                  title: 'ID autofill',
                  currentStep: 2,
                  onBack: _failed ? _retryOrGoBack : null,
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
                        _failed ? 'Processing failed' : 'Reading your ID',
                        style: AppTypography.screenHeadline,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _failed
                            ? _failureMessage ??
                                'Could not extract information. Please try again.'
                            : 'Extracting information from your ID...',
                        style: AppTypography.bodyMedium,
                      ),
                      const SizedBox(height: 22),

                      // ID Image Preview
                      Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: AppColors.badgeBg,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        padding: const EdgeInsets.all(16),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.file(
                            widget.imageFile,
                            fit: BoxFit.contain,
                            height: 180,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      if (!_failed) ...[
                        // Progress Bar
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 100),
                          height: 6,
                          child: LinearProgressIndicator(
                            value: _progress,
                            backgroundColor: AppColors.stepInactiveBg,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              AppColors.brandDarkGreen,
                            ),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        const SizedBox(height: 10),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _statusLabel,
                              style: AppTypography.helperText.copyWith(
                                color: AppColors.brandDarkGreen,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              _percentLabel,
                              style: AppTypography.helperText.copyWith(
                                color: AppColors.brandDarkGreen,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Sample OCR only. No identity verification is performed.',
                          style: AppTypography.helperText,
                        ),
                      ] else ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.errorBg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppColors.errorRed.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.error_outline_rounded,
                                  size: 18, color: AppColors.errorRed),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _failureMessage ?? 'Processing failed.',
                                  style: AppTypography.errorText,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),

              // Bottom button
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: _failed
                          ? FilledButton(
                              onPressed: _retryOrGoBack,
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.brandDarkGreen,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              child: Text(
                                'Try Again',
                                style: AppTypography.buttonText,
                              ),
                            )
                          : Container(
                              decoration: BoxDecoration(
                                color: AppColors.btnDisabledBg,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              alignment: Alignment.center,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (!_done)
                                    const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppColors.textDisabled,
                                      ),
                                    ),
                                  if (!_done) const SizedBox(width: 10),
                                  Text(
                                    _done ? 'Done' : 'Checking Document...',
                                    style: AppTypography.buttonTextDisabled,
                                  ),
                                ],
                              ),
                            ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Simulated extraction · no OCR service connected.',
                      style: AppTypography.helperText,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _ProcessingPhase { preprocessing, reading, finishing }
