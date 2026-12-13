import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'primary_button.dart';

enum LegalDocumentType {
  termsAndConditions,
  privacyPolicy,
}

Future<void> showLegalDocumentSheet(
  BuildContext context, {
  required LegalDocumentType documentType,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) {
      return _LegalDocumentSheetContent(documentType: documentType);
    },
  );
}

class _LegalSection {
  final String heading;
  final String body;

  const _LegalSection({
    required this.heading,
    required this.body,
  });
}

class _LegalDocumentSheetContent extends StatelessWidget {
  final LegalDocumentType documentType;

  const _LegalDocumentSheetContent({
    required this.documentType,
  });

  bool get _isTerms => documentType == LegalDocumentType.termsAndConditions;

  String get _badgeLabel => _isTerms ? 'LEGAL · TERMS' : 'LEGAL · PRIVACY';

  String get _title =>
      _isTerms ? 'Terms and Conditions' : 'Privacy Policy';

  String get _subtitle => _isTerms
      ? 'Effective for your RideWise account and bike fitting experience.'
      : 'How RideWise handles your profile, fitting, and device data.';

  List<_LegalSection> get _sections => _isTerms
      ? const [
          _LegalSection(
            heading: '1. Using RideWise',
            body:
                'By creating or signing in to a RideWise account, you agree to provide accurate account information and keep your login credentials secure. You are responsible for activity performed under your account.',
          ),
          _LegalSection(
            heading: '2. Bike Fit & Riding Guidance',
            body:
                'RideWise helps cyclists explore bicycle recommendations and connect with bicycle fitters. Fit suggestions and measurements are informational and do not replace professional medical or physical therapy advice.',
          ),
          _LegalSection(
            heading: '3. Bicycle Fitter Accounts',
            body:
                'Users registering as Bicycle Fitters agree to submit truthful practice details, experience information, and authentic supporting credentials for review.',
          ),
          _LegalSection(
            heading: '4. Respectful Use',
            body:
                'Do not misuse the app, impersonate another rider or fitter, or attempt to bypass verification or security checks.',
          ),
        ]
      : const [
          _LegalSection(
            heading: '1. Information You Provide',
            body:
                'RideWise collects the details you enter during registration and onboarding, such as your name, username, email address, mobile number, date of birth, gender, and optional professional fitter details.',
          ),
          _LegalSection(
            heading: '2. On-Device Storage & Security',
            body:
                'Your account profile and hashed credentials are stored locally on your device. Passwords are protected using salted PBKDF2 hashing and are never saved in plaintext.',
          ),
          _LegalSection(
            heading: '3. ID Scan & Face Verification',
            body:
                'ID document OCR and face verification are optional. Temporary images captured during verification are processed on-device and cleared once verification finishes or is cancelled.',
          ),
          _LegalSection(
            heading: '4. Your Choices',
            body:
                'You can skip optional identity verification steps, sign out at any time, or clear app data from your device settings to remove locally stored account information.',
          ),
        ];

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.82;

    return SafeArea(
      key: const Key('legal_document_sheet'),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Drag handle
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.cardBorder,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Header row
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.badgeBg,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            _badgeLabel,
                            style: AppTypography.badgeText,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _title,
                          style: AppTypography.screenHeadline.copyWith(
                            fontSize: 22,
                            height: 28 / 22,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _subtitle,
                          style: AppTypography.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    key: const Key('legal_document_close_button'),
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(height: 1, color: AppColors.cardBorder),
              const SizedBox(height: 16),

              // Scrollable document sections
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (int i = 0; i < _sections.length; i++) ...[
                        Text(
                          _sections[i].heading,
                          style: AppTypography.inputLabel.copyWith(
                            color: AppColors.brandDarkGreen,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _sections[i].body,
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.textDark,
                            height: 1.5,
                          ),
                        ),
                        if (i < _sections.length - 1)
                          const SizedBox(height: 16),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              PrimaryButton(
                key: const Key('legal_document_done_button'),
                label: 'Close',
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
