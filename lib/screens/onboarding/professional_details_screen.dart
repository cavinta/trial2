import 'package:flutter/material.dart';
import '../../models/local_account.dart';
import '../../models/professional_document.dart';
import '../../models/registration_data.dart';
import '../../services/account_repository.dart';
import '../../services/local_account_service.dart';
import '../../services/professional_document_picker_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../widgets/custom_dropdown_field.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/registration_nav_header.dart';

/// Professional Details Screen — Step 2 of 2 (Figma node 5-12065)
class ProfessionalDetailsScreen extends StatefulWidget {
  final LocalAccount account;
  final RegistrationData registrationData;
  final LocalAccountService? localAccountService;
  final AccountRepository? accountRepository;
  final ProfessionalDocumentPicker documentPicker;
  final ValueChanged<LocalAccount> onSubmitSuccess;
  final VoidCallback? onBack;

  const ProfessionalDetailsScreen({
    super.key,
    required this.account,
    required this.registrationData,
    this.localAccountService,
    this.accountRepository,
    this.documentPicker = const DeviceProfessionalDocumentPicker(),
    required this.onSubmitSuccess,
    this.onBack,
  }) : assert(
          localAccountService != null || accountRepository != null,
          'Either localAccountService or accountRepository must be provided.',
        );

  @override
  State<ProfessionalDetailsScreen> createState() =>
      _ProfessionalDetailsScreenState();
}

class _ProfessionalDetailsScreenState extends State<ProfessionalDetailsScreen> {
  String? _selectedYears;
  String? _selectedSpecialization;

  bool _hasAttemptedSubmit = false;
  bool _isPickingCert = false;
  bool _isPickingSupporting = false;
  bool _isSubmitting = false;

  String? _yearsError;
  String? _specializationError;
  String? _certError;
  String? _supportingError;
  String? _submissionError;

  @override
  void initState() {
    super.initState();
    _selectedYears = widget.registrationData.yearsOfExperience;
    _selectedSpecialization = widget.registrationData.specialization;
  }

  void _syncDropdowns() {
    widget.registrationData.updateProfessionalDetails(
      yearsOfExperience: _selectedYears,
      specialization: _selectedSpecialization,
    );
  }

  bool _validateForm() {
    final yearsError =
        (_selectedYears == null || _selectedYears!.isEmpty)
            ? 'Please select your years of experience'
            : null;
    final specializationError =
        (_selectedSpecialization == null || _selectedSpecialization!.isEmpty)
            ? 'Please select a specialization'
            : null;
    final certError = widget.registrationData.certifications.isEmpty
        ? 'Please upload at least one certification document'
        : null;

    setState(() {
      _yearsError = yearsError;
      _specializationError = specializationError;
      _certError = certError;
    });

    return yearsError == null &&
        specializationError == null &&
        certError == null;
  }

  Future<void> _pickCertifications() async {
    if (_isPickingCert) return;
    setState(() {
      _isPickingCert = true;
      _certError = null;
      _submissionError = null;
    });

    final result = await widget.documentPicker.pickCertifications();
    if (!mounted) return;

    setState(() {
      _isPickingCert = false;
    });

    if (result.cancelled) return;

    for (final doc in result.documents) {
      widget.registrationData.addCertification(doc);
    }

    if (result.errorMessage != null) {
      setState(() {
        _certError = result.errorMessage;
      });
    } else if (_hasAttemptedSubmit) {
      _validateForm();
    } else {
      setState(() {});
    }
  }

  Future<void> _pickSupportingDocuments() async {
    if (_isPickingSupporting) return;
    setState(() {
      _isPickingSupporting = true;
      _supportingError = null;
      _submissionError = null;
    });

    final result = await widget.documentPicker.pickSupportingDocuments();
    if (!mounted) return;

    setState(() {
      _isPickingSupporting = false;
    });

    if (result.cancelled) return;

    for (final doc in result.documents) {
      widget.registrationData.addSupportingDocument(doc);
    }

    if (result.errorMessage != null) {
      setState(() {
        _supportingError = result.errorMessage;
      });
    } else {
      setState(() {});
    }
  }

  Future<void> _reviewDocument({
    required ProfessionalDocument document,
    required String sectionLabel,
    required VoidCallback onRemove,
  }) async {
    final shouldRemove = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sectionLabel.toUpperCase(),
                  style: AppTypography.stepTag,
                ),
                const SizedBox(height: 8),
                Text(
                  document.name,
                  style: AppTypography.cardTitle.copyWith(fontSize: 18),
                ),
                const SizedBox(height: 6),
                Text(
                  '${document.displayExtension} · ${document.formattedSize}',
                  style: AppTypography.bodySmall,
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('review_sheet_remove_button'),
                        onPressed: () => Navigator.of(sheetContext).pop(true),
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 18,
                          color: AppColors.errorRed,
                        ),
                        label: Text(
                          'Remove file',
                          style: AppTypography.buttonText.copyWith(
                            color: AppColors.errorRed,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: AppColors.errorBg,
                          side: BorderSide(
                            color: AppColors.errorRed.withValues(alpha: 0.35),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.of(sheetContext).pop(false),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.brandDarkGreen,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          'Done',
                          style: AppTypography.buttonText,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );

    if (shouldRemove == true && mounted) {
      onRemove();
    }
  }

  Future<void> _handleSubmit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _hasAttemptedSubmit = true;
      _submissionError = null;
    });
    _syncDropdowns();

    if (!_validateForm()) return;

    setState(() {
      _isSubmitting = true;
    });

    try {
      final repository =
          widget.accountRepository ?? widget.localAccountService!;
      widget.registrationData.markProfessionalSubmitted();
      final updatedAccount = await repository.saveProfessionalRegistration(
        accountId: widget.account.id,
        data: widget.registrationData,
      );
      if (!mounted) return;
      widget.onSubmitSuccess(updatedAccount);
    } on AccountRepositoryException catch (e) {
      if (!mounted) return;
      setState(() {
        _submissionError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submissionError =
            'Unable to save your professional details. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.registrationData,
      builder: (context, _) {
        final certifications = widget.registrationData.certifications;
        final supportingDocs = widget.registrationData.supportingDocuments;

        return Scaffold(
          backgroundColor: AppColors.screenBg,
          body: SafeArea(
            child: Column(
              children: [
                // Navigation Header & 2-step Progress (2 of 2)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24.0),
                  child: RegistrationNavHeader(
                    title: 'Professional registration',
                    currentStep: 2,
                    totalSteps: 2,
                    onBack: () {
                      _syncDropdowns();
                      if (widget.onBack != null) {
                        widget.onBack!();
                      } else {
                        Navigator.of(context).maybePop();
                      }
                    },
                  ),
                ),
                const SizedBox(height: 12),

                // Scrollable Form Content
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 24.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 10),
                        Text(
                          'PROFESSIONAL / 2 OF 2',
                          style: AppTypography.stepTag,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Built on experience',
                          style: AppTypography.screenHeadline,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Show cyclists what you bring to every fit.',
                          style: AppTypography.bodyMedium,
                        ),
                        const SizedBox(height: 24),

                        // Years of experience dropdown (1–20)
                        CustomDropdownField(
                          key: const Key('pro_years_dropdown'),
                          label: 'Years of experience',
                          hint: 'Select years of experience',
                          value: _selectedYears,
                          items: RegistrationData.yearsOfExperienceOptions,
                          errorText: _yearsError,
                          onChanged: (value) {
                            setState(() {
                              _selectedYears = value;
                            });
                            _syncDropdowns();
                            if (_hasAttemptedSubmit) _validateForm();
                          },
                        ),
                        const SizedBox(height: 18),

                        // Specialization dropdown (3 exact options)
                        CustomDropdownField(
                          key: const Key('pro_specialization_dropdown'),
                          label: 'Specialization',
                          hint: 'Select specialization',
                          value: _selectedSpecialization,
                          items: RegistrationData.specializationOptions,
                          errorText: _specializationError,
                          onChanged: (value) {
                            setState(() {
                              _selectedSpecialization = value;
                            });
                            _syncDropdowns();
                            if (_hasAttemptedSubmit) _validateForm();
                          },
                        ),
                        const SizedBox(height: 20),

                        // Certifications and credentials
                        Text(
                          'Certifications and credentials',
                          style: AppTypography.inputLabel,
                        ),
                        const SizedBox(height: 8),

                        if (certifications.isEmpty)
                          _UploadPromptCard(
                            key: const Key('pro_upload_certification_card'),
                            icon: Icons.file_upload_outlined,
                            title: 'Upload certification document',
                            subtitle: 'PDF or supported document (.pdf, .doc)',
                            isLoading: _isPickingCert,
                            hasError: _certError != null,
                            onTap: _pickCertifications,
                          )
                        else ...[
                          ...List.generate(certifications.length, (index) {
                            final doc = certifications[index];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _UploadedDocumentCard(
                                key: Key('pro_certification_item_$index'),
                                document: doc,
                                removeButtonKey:
                                    Key('pro_remove_certification_$index'),
                                onTap: () => _reviewDocument(
                                  document: doc,
                                  sectionLabel: 'Certification document',
                                  onRemove: () {
                                    widget.registrationData
                                        .removeCertificationAt(index);
                                    if (_hasAttemptedSubmit) _validateForm();
                                  },
                                ),
                                onRemove: () {
                                  widget.registrationData
                                      .removeCertificationAt(index);
                                  if (_hasAttemptedSubmit) _validateForm();
                                },
                              ),
                            );
                          }),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              key: const Key('pro_add_another_cert_button'),
                              onPressed:
                                  _isPickingCert ? null : _pickCertifications,
                              icon: const Icon(
                                Icons.add_rounded,
                                size: 18,
                                color: AppColors.brandDarkGreen,
                              ),
                              label: Text(
                                'Add another certification',
                                style: AppTypography.linkText,
                              ),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 4,
                                ),
                              ),
                            ),
                          ),
                        ],

                        if (_certError != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            _certError!,
                            style: AppTypography.errorText,
                          ),
                        ],
                        const SizedBox(height: 20),

                        // Supporting documents
                        Text(
                          'Supporting documents',
                          style: AppTypography.inputLabel,
                        ),
                        const SizedBox(height: 8),

                        ...List.generate(supportingDocs.length, (index) {
                          final doc = supportingDocs[index];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _UploadedDocumentCard(
                              key: Key('pro_supporting_item_$index'),
                              document: doc,
                              removeButtonKey:
                                  Key('pro_remove_supporting_$index'),
                              onTap: () => _reviewDocument(
                                document: doc,
                                sectionLabel: 'Supporting document',
                                onRemove: () {
                                  widget.registrationData
                                      .removeSupportingDocumentAt(index);
                                },
                              ),
                              onRemove: () {
                                widget.registrationData
                                    .removeSupportingDocumentAt(index);
                              },
                            ),
                          );
                        }),

                        _UploadPromptCard(
                          key: const Key('pro_upload_supporting_card'),
                          icon: Icons.file_upload_outlined,
                          title: 'Add proof of your practice',
                          subtitle: 'Business permit, license or portfolio',
                          isLoading: _isPickingSupporting,
                          hasError: _supportingError != null,
                          onTap: _pickSupportingDocuments,
                        ),

                        if (_supportingError != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            _supportingError!,
                            style: AppTypography.errorText,
                          ),
                        ],
                        const SizedBox(height: 12),

                        Text(
                          'Optional · Credentials are reviewed separately from identity.',
                          style: AppTypography.helperText,
                        ),

                        if (_submissionError != null) ...[
                          const SizedBox(height: 14),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.errorBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color:
                                    AppColors.errorRed.withValues(alpha: 0.4),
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
                                    _submissionError!,
                                    style: AppTypography.errorText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ),

                // Bottom Action Dock (NO Skip button on Professional Details)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 10, 24, 24),
                  child: PrimaryButton(
                    key: const Key('pro_submit_for_review_button'),
                    label: 'Submit for Review',
                    isLoading: _isSubmitting,
                    onPressed: _handleSubmit,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _UploadedDocumentCard extends StatelessWidget {
  final ProfessionalDocument document;
  final Key? removeButtonKey;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const _UploadedDocumentCard({
    super.key,
    required this.document,
    this.removeButtonKey,
    required this.onTap,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Row(
            children: [
              Icon(
                document.isImage
                    ? Icons.image_outlined
                    : Icons.description_outlined,
                color: AppColors.brandDarkGreen,
                size: 24,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      document.name,
                      style: AppTypography.inputLabel.copyWith(
                        color: AppColors.brandDarkGreen,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${document.formattedSize} · Ready to submit',
                      style: AppTypography.helperText,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.check_rounded,
                color: AppColors.brandDarkGreen,
                size: 20,
              ),
              IconButton(
                key: removeButtonKey,
                tooltip: 'Remove file',
                onPressed: onRemove,
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UploadPromptCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool isLoading;
  final bool hasError;
  final VoidCallback onTap;

  const _UploadPromptCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.isLoading,
    required this.hasError,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: isLoading ? null : onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: hasError ? AppColors.errorRed : AppColors.cardBorder,
              width: hasError ? 1.3 : 1.0,
            ),
          ),
          child: Row(
            children: [
              if (isLoading)
                const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.brandDarkGreen,
                  ),
                )
              else
                Icon(
                  icon,
                  color: AppColors.brandDarkGreen,
                  size: 24,
                ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.inputLabel.copyWith(
                        color: AppColors.brandDarkGreen,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: AppTypography.helperText,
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
