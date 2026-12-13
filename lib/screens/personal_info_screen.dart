import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/extracted_id_data.dart';
import '../models/registration_data.dart';
import '../services/account_repository.dart';
import '../services/local_account_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../utils/philippine_phone_utils.dart';
import '../widgets/custom_dropdown_field.dart';
import '../widgets/custom_text_field.dart';
import '../widgets/primary_button.dart';
import '../widgets/registration_nav_header.dart';
import 'onboarding/id_selection_screen.dart';

class PersonalInfoScreen extends StatefulWidget {
  final RegistrationData registrationData;
  final LocalAccountService? localAccountService;
  final RegistrationAvailabilityChecker? availabilityChecker;
  final VoidCallback? onContinue;
  final VoidCallback? onBack;

  const PersonalInfoScreen({
    super.key,
    required this.registrationData,
    this.localAccountService,
    this.availabilityChecker,
    this.onContinue,
    this.onBack,
  });

  @override
  State<PersonalInfoScreen> createState() => _PersonalInfoScreenState();
}

class _PersonalInfoScreenState extends State<PersonalInfoScreen> {
  late final TextEditingController _firstNameController;
  late final TextEditingController _lastNameController;
  late final TextEditingController _usernameController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;
  late final TextEditingController _dobController;

  DateTime? _selectedDob;
  String? _selectedGender;
  bool _hasAttemptedSubmit = false;
  bool _isCheckingDuplicates = false;

  String? _firstNameError;
  String? _lastNameError;
  String? _usernameError;
  String? _emailError;
  String? _phoneError;
  String? _dobError;
  String? _genderError;

  static final RegExp _digitsRegex = RegExp(r'[0-9]');
  static final TextInputFormatter _noDigitsFormatter =
      FilteringTextInputFormatter.deny(_digitsRegex);
  static final RegExp _usernameRegex = RegExp(r'^@?[a-zA-Z0-9._]{3,20}$');
  static final RegExp _emailRegex =
      RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$');

  @override
  void initState() {
    super.initState();
    final data = widget.registrationData;
    _firstNameController = TextEditingController(text: data.firstName);
    _lastNameController = TextEditingController(text: data.lastName);
    _usernameController = TextEditingController(text: data.username);
    _emailController = TextEditingController(text: data.email);
    _phoneController = TextEditingController(
      text: PhilippinePhoneUtils.formatForDisplay(data.mobileNumber),
    );
    _selectedDob = data.dateOfBirth;
    _dobController = TextEditingController(
      text: _selectedDob != null
          ? RegistrationData.formatDateForDisplay(_selectedDob!)
          : '',
    );
    _selectedGender =
        RegistrationData.genderOptions.contains(data.gender) ? data.gender : null;
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _dobController.dispose();
    super.dispose();
  }

  void _syncToState() {
    widget.registrationData.updatePersonalInfo(
      firstName: _firstNameController.text,
      lastName: _lastNameController.text,
      username: _usernameController.text,
      email: _emailController.text,
      mobileNumber:
          PhilippinePhoneUtils.normalizeForStorage(_phoneController.text),
      dateOfBirth: _selectedDob,
      gender: _selectedGender,
    );
  }

  bool _validateFields() {
    final firstName = _firstNameController.text.trim();
    final lastName = _lastNameController.text.trim();
    final username = _usernameController.text.trim();
    final email = _emailController.text.trim();
    final String? phoneError =
        PhilippinePhoneUtils.validate(_phoneController.text);

    String? firstNameError;
    if (firstName.isEmpty) {
      firstNameError = 'First name is required';
    } else if (_digitsRegex.hasMatch(firstName)) {
      firstNameError = 'First name cannot contain numbers';
    }

    String? lastNameError;
    if (lastName.isEmpty) {
      lastNameError = 'Last name is required';
    } else if (_digitsRegex.hasMatch(lastName)) {
      lastNameError = 'Last name cannot contain numbers';
    }

    String? usernameError;
    if (username.isEmpty) {
      usernameError = 'Username is required';
    } else if (!_usernameRegex.hasMatch(username)) {
      usernameError =
          'Use 3–20 letters, numbers, dots, or underscores (no spaces)';
    }

    String? emailError;
    if (email.isEmpty) {
      emailError = 'Email address is required';
    } else if (!_emailRegex.hasMatch(email)) {
      emailError = 'Enter a valid email address';
    }

    String? dobError;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (_selectedDob == null) {
      dobError = 'Date of birth is required';
    } else if (_selectedDob!.isAfter(today)) {
      dobError = 'Date of birth cannot be in the future';
    }

    String? genderError;
    if (_selectedGender == null ||
        _selectedGender!.isEmpty ||
        !RegistrationData.genderOptions.contains(_selectedGender)) {
      genderError = 'Please select a gender';
    }

    setState(() {
      _firstNameError = firstNameError;
      _lastNameError = lastNameError;
      _usernameError = usernameError;
      _emailError = emailError;
      _phoneError = phoneError;
      _dobError = dobError;
      _genderError = genderError;
    });

    return firstNameError == null &&
        lastNameError == null &&
        usernameError == null &&
        emailError == null &&
        phoneError == null &&
        dobError == null &&
        genderError == null;
  }

  Future<void> _pickDateOfBirth() async {
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final defaultInitial = DateTime(now.year - 25, now.month, now.day);
    final initialDate = _selectedDob != null && !_selectedDob!.isAfter(today)
        ? _selectedDob!
        : defaultInitial;

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(1900, 1, 1),
      lastDate: today,
      helpText: 'Select date of birth',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.brandDarkGreen,
              onPrimary: Colors.white,
              surface: AppColors.screenBg,
              onSurface: AppColors.textDark,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null && mounted) {
      setState(() {
        _selectedDob = picked;
        _dobController.text = RegistrationData.formatDateForDisplay(picked);
      });
      _syncToState();
      if (_hasAttemptedSubmit) _validateFields();
    }
  }

  Future<void> _handleContinue() async {
    if (_isCheckingDuplicates) return;
    setState(() {
      _hasAttemptedSubmit = true;
    });
    _syncToState();
    if (!_validateFields()) return;

    final checker = widget.availabilityChecker ?? widget.localAccountService;
    if (checker == null) {
      widget.onContinue?.call();
      return;
    }

    setState(() {
      _isCheckingDuplicates = true;
    });

    try {
      final duplicates = await checker.checkDuplicateRegistrationFields(
        username: _usernameController.text,
        email: _emailController.text,
        mobileNumber: _phoneController.text,
      );
      if (!mounted) return;

      if (duplicates.hasAnyConflict) {
        setState(() {
          _usernameError = duplicates.usernameError;
          _emailError = duplicates.emailError;
          _phoneError = duplicates.mobileNumberError;
        });
        return;
      }

      widget.onContinue?.call();
    } on AccountRepositoryException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: AppColors.errorRed,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isCheckingDuplicates = false;
        });
      }
    }
  }

  void _onFieldChanged() {
    _syncToState();
    if (_hasAttemptedSubmit) _validateFields();
  }

  /// Opens the ID Selection flow. On return, applies non-null extracted fields
  /// to the matching form controllers WITHOUT clearing existing values.
  Future<void> _openIdScan() async {
    _syncToState();
    if (!mounted) return;

    final result = await Navigator.of(context).push<ExtractedIdData>(
      MaterialPageRoute(
        builder: (_) => IdSelectionScreen(
          onBack: () => Navigator.of(context).pop(),
          onAutofillComplete: (data) => Navigator.of(context).pop(data),
        ),
      ),
    );

    if (result == null || !mounted) return;
    if (!result.wasSuccessful || !result.hasAnyField) return;

    setState(() {
      // Only overwrite if the extracted value is non-null (never blank a field)
      if (result.firstName != null && result.firstName!.isNotEmpty) {
        _firstNameController.text = result.firstName!;
      }
      if (result.lastName != null && result.lastName!.isNotEmpty) {
        _lastNameController.text = result.lastName!;
      }
      if (result.dateOfBirth != null) {
        _selectedDob = result.dateOfBirth;
        _dobController.text =
            RegistrationData.formatDateForDisplay(result.dateOfBirth!);
      }
      if (result.gender != null && result.gender!.isNotEmpty) {
        // Map OCR gender to dropdown options
        final matched = RegistrationData.genderOptions.firstWhere(
          (opt) => opt.toLowerCase() == result.gender!.toLowerCase(),
          orElse: () => '',
        );
        if (matched.isNotEmpty) {
          _selectedGender = matched;
        }
      }
    });

    _syncToState();
    if (_hasAttemptedSubmit) _validateFields();

    if (result.hasAnyField && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Information autofilled from your ID. Please review and edit if needed.',
            style: AppTypography.helperText.copyWith(color: Colors.white),
          ),
          backgroundColor: AppColors.brandDarkGreen,
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          margin: const EdgeInsets.all(16),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.screenBg,
      body: SafeArea(
        child: Column(
          children: [
            // Navigation Header & Progress
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: RegistrationNavHeader(
                title: 'Create your account',
                currentStep: 2,
                onBack: () {
                  _syncToState();
                  widget.onBack?.call();
                },
              ),
            ),
            const SizedBox(height: 10),

            // Scrollable Content Body
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 10),

                    Text('A little about you', style: AppTypography.screenHeadline),
                    const SizedBox(height: 6),
                    Text(
                      "Let's make your next ride feel like you.",
                      style: AppTypography.bodyMedium,
                    ),
                    const SizedBox(height: 18),

                    // ── SCAN ID TO AUTOFILL — now functional ─────────────────
                    Material(
                      color: AppColors.badgeBg,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        onTap: _openIdScan,
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.document_scanner_outlined,
                                color: AppColors.brandDarkGreen,
                                size: 24,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Scan ID to Autofill Information',
                                      style: AppTypography.inputLabel.copyWith(
                                        color: AppColors.brandDarkGreen,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'Scan your valid ID to automatically fill in your personal information.',
                                      style: AppTypography.helperText,
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: AppColors.brandDarkGreen,
                                size: 20,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'ID scanning only autofills your form. It does not verify your identity.',
                      style: AppTypography.helperText,
                    ),
                    const SizedBox(height: 18),

                    // First Name & Last Name
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: CustomTextField(
                            label: 'First name',
                            hint: 'Alex',
                            controller: _firstNameController,
                            inputFormatters: [_noDigitsFormatter],
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            errorText: _firstNameError,
                            onChanged: (_) => _onFieldChanged(),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: CustomTextField(
                            label: 'Last name',
                            hint: 'Morgan',
                            controller: _lastNameController,
                            inputFormatters: [_noDigitsFormatter],
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            errorText: _lastNameError,
                            onChanged: (_) => _onFieldChanged(),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    CustomTextField(
                      label: 'Username',
                      hint: 'alexrides',
                      controller: _usernameController,
                      textInputAction: TextInputAction.next,
                      errorText: _usernameError,
                      onChanged: (_) => _onFieldChanged(),
                    ),
                    const SizedBox(height: 14),

                    CustomTextField(
                      label: 'Email address',
                      hint: 'alex.morgan@example.com',
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      controller: _emailController,
                      errorText: _emailError,
                      onChanged: (_) => _onFieldChanged(),
                    ),
                    const SizedBox(height: 14),

                    CustomTextField(
                      label: 'Mobile number',
                      hint: PhilippinePhoneUtils.exampleDisplayNumber,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.next,
                      inputFormatters: const [
                        PhilippineMobileNumberFormatter(),
                      ],
                      controller: _phoneController,
                      errorText: _phoneError,
                      onChanged: (_) => _onFieldChanged(),
                    ),
                    const SizedBox(height: 14),

                    CustomTextField(
                      label: 'Date of birth',
                      hint: 'Select your date of birth',
                      readOnly: true,
                      controller: _dobController,
                      errorText: _dobError,
                      onTap: _pickDateOfBirth,
                      suffixIcon: IconButton(
                        icon: const Icon(
                          Icons.calendar_today_outlined,
                          color: AppColors.textMuted,
                          size: 19,
                        ),
                        onPressed: _pickDateOfBirth,
                      ),
                    ),
                    const SizedBox(height: 14),

                    CustomDropdownField(
                      label: 'Gender',
                      hint: 'Select Gender',
                      value: _selectedGender,
                      items: RegistrationData.genderOptions,
                      errorText: _genderError,
                      onChanged: (value) {
                        setState(() {
                          _selectedGender = value;
                        });
                        _onFieldChanged();
                      },
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),

            // Action Dock
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PrimaryButton(
                    label: 'Continue',
                    isLoading: _isCheckingDuplicates,
                    onPressed: _handleContinue,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Your information stays private and secure.',
                    style: AppTypography.helperText,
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
