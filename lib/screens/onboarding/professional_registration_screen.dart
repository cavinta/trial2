import 'package:flutter/material.dart';
import '../../models/registration_data.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/registration_nav_header.dart';

/// Professional Registration Screen — Step 1 of 2 (Figma node 5-12060)
class ProfessionalRegistrationScreen extends StatefulWidget {
  final RegistrationData registrationData;
  final VoidCallback onContinue;
  final VoidCallback onSkip;
  final VoidCallback? onBack;

  const ProfessionalRegistrationScreen({
    super.key,
    required this.registrationData,
    required this.onContinue,
    required this.onSkip,
    this.onBack,
  });

  @override
  State<ProfessionalRegistrationScreen> createState() =>
      _ProfessionalRegistrationScreenState();
}

class _ProfessionalRegistrationScreenState
    extends State<ProfessionalRegistrationScreen> {
  late final TextEditingController _displayNameController;
  late final TextEditingController _shopNameController;
  late final TextEditingController _addressController;

  bool _hasAttemptedSubmit = false;
  String? _displayNameError;
  String? _shopNameError;
  String? _addressError;

  @override
  void initState() {
    super.initState();
    final data = widget.registrationData;
    _displayNameController =
        TextEditingController(text: data.professionalDisplayName);
    _shopNameController = TextEditingController(text: data.shopOrBusinessName);
    _addressController = TextEditingController(text: data.businessAddress);
  }

  @override
  void dispose() {
    _displayNameController.dispose();
    _shopNameController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  void _syncToState() {
    widget.registrationData.updateProfessionalPractice(
      professionalDisplayName: _displayNameController.text,
      shopOrBusinessName: _shopNameController.text,
      businessAddress: _addressController.text,
    );
  }

  bool _validateFields() {
    final displayName = _displayNameController.text.trim();
    final shopName = _shopNameController.text.trim();
    final address = _addressController.text.trim();

    final displayNameError =
        displayName.isEmpty ? 'Professional display name is required' : null;
    final shopNameError =
        shopName.isEmpty ? 'Shop or business name is required' : null;
    final addressError =
        address.isEmpty ? 'Business address is required' : null;

    setState(() {
      _displayNameError = displayNameError;
      _shopNameError = shopNameError;
      _addressError = addressError;
    });

    return displayNameError == null &&
        shopNameError == null &&
        addressError == null;
  }

  void _onFieldChanged() {
    _syncToState();
    if (_hasAttemptedSubmit) _validateFields();
  }

  void _handleContinue() {
    FocusScope.of(context).unfocus();
    setState(() {
      _hasAttemptedSubmit = true;
    });
    _syncToState();
    if (_validateFields()) {
      widget.onContinue();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.screenBg,
      body: SafeArea(
        child: Column(
          children: [
            // Navigation Header & 2-step Progress (1 of 2)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: RegistrationNavHeader(
                title: 'Professional registration',
                currentStep: 1,
                totalSteps: 2,
                onBack: () {
                  _syncToState();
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
                      'PROFESSIONAL / 1 OF 2',
                      style: AppTypography.stepTag,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Your expertise.\nTheir better ride.',
                      style: AppTypography.screenHeadline,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Introduce your fitting practice to cyclists.',
                      style: AppTypography.bodyMedium,
                    ),
                    const SizedBox(height: 26),

                    CustomTextField(
                      key: const Key('pro_display_name_field'),
                      label: 'Professional display name',
                      hint: 'Alex Morgan · Bicycle Fitter',
                      controller: _displayNameController,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      errorText: _displayNameError,
                      onChanged: (_) => _onFieldChanged(),
                    ),
                    const SizedBox(height: 16),

                    CustomTextField(
                      key: const Key('pro_shop_name_field'),
                      label: 'Shop or business name',
                      hint: 'Cadence Fit Studio',
                      controller: _shopNameController,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      errorText: _shopNameError,
                      onChanged: (_) => _onFieldChanged(),
                    ),
                    const SizedBox(height: 16),

                    CustomTextField(
                      key: const Key('pro_business_address_field'),
                      label: 'Business address',
                      hint: '1840 Market Street, San Francisco, CA',
                      controller: _addressController,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.done,
                      errorText: _addressError,
                      onChanged: (_) => _onFieldChanged(),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),

            // Bottom Action Dock
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 10, 24, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Professional details are separate from your personal identity. You can finish setup later.',
                    style: AppTypography.helperText,
                  ),
                  const SizedBox(height: 16),
                  PrimaryButton(
                    key: const Key('pro_registration_continue_button'),
                    label: 'Continue',
                    onPressed: _handleContinue,
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: OutlinedButton(
                      key: const Key('pro_registration_skip_button'),
                      onPressed: () {
                        _syncToState();
                        widget.onSkip();
                      },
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
                        'Skip Professional Setup for Now',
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
}
