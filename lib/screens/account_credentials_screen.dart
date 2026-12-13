import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../models/local_account.dart';
import '../models/registration_data.dart';
import '../services/account_repository.dart';
import '../services/local_account_service.dart';
import '../services/registration_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../widgets/custom_text_field.dart';
import '../widgets/legal_document_sheet.dart';
import '../widgets/primary_button.dart';
import '../widgets/registration_nav_header.dart';

class AccountCredentialsScreen extends StatefulWidget {
  final RegistrationData registrationData;
  final RegistrationService registrationService;
  final ValueChanged<LocalAccount>? onRegistrationSuccess;
  final ValueChanged<RegistrationSubmissionResult>? onEmailVerificationRequired;
  final VoidCallback? onBack;

  const AccountCredentialsScreen({
    super.key,
    required this.registrationData,
    required this.registrationService,
    this.onRegistrationSuccess,
    this.onEmailVerificationRequired,
    this.onBack,
  });

  @override
  State<AccountCredentialsScreen> createState() =>
      _AccountCredentialsScreenState();
}

class _AccountCredentialsScreenState extends State<AccountCredentialsScreen> {
  late final TextEditingController _passwordController;
  late final TextEditingController _confirmPasswordController;
  late final TapGestureRecognizer _termsTapRecognizer;
  late final TapGestureRecognizer _privacyTapRecognizer;

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _acceptedTerms = false;
  bool _hasAttemptedSubmit = false;
  bool _isSubmitting = false;
  String? _submissionError;

  static final RegExp _upperRegex = RegExp(r'[A-Z]');
  static final RegExp _lowerRegex = RegExp(r'[a-z]');
  static final RegExp _numberRegex = RegExp(r'[0-9]');
  static final RegExp _specialRegex =
      RegExp(r'''[!@#$%^&*(),.?":{}|<>_\-+=/\\[\]~`]''');

  @override
  void initState() {
    super.initState();
    final data = widget.registrationData;
    _passwordController = TextEditingController(text: data.password);
    _confirmPasswordController =
        TextEditingController(text: data.confirmPassword);
    _acceptedTerms = data.acceptedTerms;
    _termsTapRecognizer = TapGestureRecognizer()
      ..onTap = () => showLegalDocumentSheet(
            context,
            documentType: LegalDocumentType.termsAndConditions,
          );
    _privacyTapRecognizer = TapGestureRecognizer()
      ..onTap = () => showLegalDocumentSheet(
            context,
            documentType: LegalDocumentType.privacyPolicy,
          );
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _termsTapRecognizer.dispose();
    _privacyTapRecognizer.dispose();
    super.dispose();
  }

  String get _password => _passwordController.text;
  String get _confirmPassword => _confirmPasswordController.text;

  bool get _hasMinLength => _password.length >= 12;
  bool get _hasUpperLower =>
      _upperRegex.hasMatch(_password) && _lowerRegex.hasMatch(_password);
  bool get _hasNumberSpecial =>
      _numberRegex.hasMatch(_password) && _specialRegex.hasMatch(_password);

  bool get _allRequirementsMet =>
      _hasMinLength && _hasUpperLower && _hasNumberSpecial;

  bool get _passwordsMatch =>
      _confirmPassword.isNotEmpty && _password == _confirmPassword;

  bool get _isFormReady =>
      _allRequirementsMet && _passwordsMatch && _acceptedTerms;

  int get _strengthScore {
    if (_password.isEmpty) return 0;
    int met = 0;
    if (_hasMinLength) met++;
    if (_hasUpperLower) met++;
    if (_hasNumberSpecial) met++;
    if (met == 0) return 1;
    if (met < 3) return met;
    return _password.length >= 16 ? 4 : 3;
  }

  String get _strengthLabel {
    switch (_strengthScore) {
      case 1:
        return 'Weak password';
      case 2:
        return 'Fair password';
      case 3:
        return 'Good password';
      case 4:
        return 'Strong password';
      default:
        return 'Password strength';
    }
  }

  Color _segmentColor(int index) {
    final score = _strengthScore;
    if (index >= score) return AppColors.stepInactiveBg;
    if (score == 1) return AppColors.strengthWeak;
    if (score == 2) return AppColors.strengthFair;
    if (score == 4 && index == 3) return AppColors.brandLime;
    return AppColors.brandDarkGreen;
  }

  Color get _strengthLabelColor {
    switch (_strengthScore) {
      case 1:
        return AppColors.strengthWeak;
      case 2:
        return AppColors.strengthFair;
      case 3:
      case 4:
        return AppColors.brandDarkGreen;
      default:
        return AppColors.textMuted;
    }
  }

  String? get _passwordError {
    if (!_hasAttemptedSubmit) return null;
    if (_password.isEmpty) return 'Password is required';
    if (!_allRequirementsMet) {
      return 'Password must meet all requirements below';
    }
    return null;
  }

  String? get _confirmPasswordError {
    if (_confirmPassword.isEmpty) {
      return _hasAttemptedSubmit ? 'Please confirm your password' : null;
    }
    if (_password != _confirmPassword) {
      return 'Passwords do not match';
    }
    return null;
  }

  void _syncToState() {
    widget.registrationData.updateCredentials(
      password: _password,
      confirmPassword: _confirmPassword,
      acceptedTerms: _acceptedTerms,
    );
  }

  Future<void> _handleCreateAccount() async {
    setState(() {
      _hasAttemptedSubmit = true;
      _submissionError = null;
    });
    _syncToState();

    if (!_isFormReady) return;

    setState(() {
      _isSubmitting = true;
    });

    try {
      final result = await widget.registrationService.submitRegistration(
        widget.registrationData,
      );
      if (!mounted) return;
      if (result.requiresEmailVerification &&
          widget.onEmailVerificationRequired != null) {
        widget.onEmailVerificationRequired!(result);
        return;
      }
      widget.onRegistrationSuccess?.call(result.account);
    } on DuplicateAccountException catch (e) {
      if (!mounted) return;
      setState(() {
        _submissionError = e.message;
      });
    } on AccountRepositoryException catch (e) {
      if (!mounted) return;
      setState(() {
        _submissionError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submissionError =
            'An unexpected error occurred while creating your account.';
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
                currentStep: 3,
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

                    // 2-line Headline
                    Text(
                      'Make it yours.\nKeep it secure.',
                      style: AppTypography.screenHeadline,
                    ),
                    const SizedBox(height: 8),

                    // Subtext
                    Text(
                      'A strong password protects every ride.',
                      style: AppTypography.bodyMedium,
                    ),
                    const SizedBox(height: 22),

                    // Password Field
                    CustomTextField(
                      label: 'Password',
                      hint: '••••••••••••',
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.next,
                      errorText: _passwordError,
                      onChanged: (_) {
                        setState(() {
                          _submissionError = null;
                        });
                        _syncToState();
                      },
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          color: AppColors.textMuted,
                          size: 20,
                        ),
                        onPressed: () {
                          setState(() {
                            _obscurePassword = !_obscurePassword;
                          });
                        },
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Password Strength Bar (4 Segments)
                    Row(
                      children: List.generate(4, (index) {
                        return Expanded(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            height: 4.5,
                            margin: EdgeInsets.only(right: index < 3 ? 6.0 : 0.0),
                            decoration: BoxDecoration(
                              color: _segmentColor(index),
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _strengthLabel,
                      style: AppTypography.helperText.copyWith(
                        fontSize: 12,
                        color: _strengthLabelColor,
                        fontWeight: _strengthScore > 0
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Confirm Password Field
                    CustomTextField(
                      label: 'Confirm password',
                      hint: '••••••••••••',
                      controller: _confirmPasswordController,
                      obscureText: _obscureConfirmPassword,
                      textInputAction: TextInputAction.done,
                      errorText: _confirmPasswordError,
                      onChanged: (_) {
                        setState(() {
                          _submissionError = null;
                        });
                        _syncToState();
                      },
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureConfirmPassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          color: AppColors.textMuted,
                          size: 20,
                        ),
                        onPressed: () {
                          setState(() {
                            _obscureConfirmPassword = !_obscureConfirmPassword;
                          });
                        },
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Password Requirements Checklist Card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.badgeBg,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        children: [
                          _buildRequirementItem(
                            'At least 12 characters',
                            _hasMinLength,
                          ),
                          const SizedBox(height: 10),
                          _buildRequirementItem(
                            'Uppercase and lowercase letters',
                            _hasUpperLower,
                          ),
                          const SizedBox(height: 10),
                          _buildRequirementItem(
                            'A number and a special character',
                            _hasNumberSpecial,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Terms and Conditions Checkbox Row
                    InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () {
                        setState(() {
                          _acceptedTerms = !_acceptedTerms;
                        });
                        _syncToState();
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            GestureDetector(
                              key: const Key('credentials_terms_checkbox'),
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                setState(() {
                                  _acceptedTerms = !_acceptedTerms;
                                });
                                _syncToState();
                              },
                              child: Container(
                                width: 20,
                                height: 20,
                                decoration: BoxDecoration(
                                  color: _acceptedTerms
                                      ? AppColors.brandDarkGreen
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: _acceptedTerms
                                        ? AppColors.brandDarkGreen
                                        : AppColors.radioBorder,
                                    width: 1.5,
                                  ),
                                ),
                                child: _acceptedTerms
                                    ? const Icon(
                                        Icons.check_rounded,
                                        size: 14,
                                        color: Colors.white,
                                      )
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text.rich(
                                TextSpan(
                                  style: AppTypography.bodySmall.copyWith(
                                    fontSize: 13,
                                    color: AppColors.textDark,
                                    height: 20 / 13,
                                  ),
                                  children: [
                                    const TextSpan(
                                      text: 'I agree to the ',
                                    ),
                                    TextSpan(
                                      text: 'Terms and Conditions',
                                      recognizer: _termsTapRecognizer,
                                      style: AppTypography.linkText.copyWith(
                                        fontSize: 13,
                                        height: 20 / 13,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.brandDarkGreen,
                                        decoration: TextDecoration.underline,
                                        decorationColor:
                                            AppColors.brandDarkGreen,
                                        decorationThickness: 1.4,
                                      ),
                                    ),
                                    const TextSpan(
                                      text: ' and have read the ',
                                    ),
                                    TextSpan(
                                      text: 'Privacy Policy',
                                      recognizer: _privacyTapRecognizer,
                                      style: AppTypography.linkText.copyWith(
                                        fontSize: 13,
                                        height: 20 / 13,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.brandDarkGreen,
                                        decoration: TextDecoration.underline,
                                        decorationColor:
                                            AppColors.brandDarkGreen,
                                        decorationThickness: 1.4,
                                      ),
                                    ),
                                    const TextSpan(text: '.'),
                                  ],
                                ),
                                softWrap: true,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_hasAttemptedSubmit && !_acceptedTerms) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Please agree to the Terms and Conditions and Privacy Policy',
                        style: AppTypography.errorText,
                      ),
                    ],
                    const SizedBox(height: 16),

                    Text(
                      'Your account comes first. Identity verification is optional.',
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
                            color: AppColors.errorRed.withValues(alpha: 0.4),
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
                    const SizedBox(height: 16),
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
                    label: 'Create Account',
                    isEnabled: _isFormReady,
                    isLoading: _isSubmitting,
                    onPressed: _isFormReady ? _handleCreateAccount : null,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Your password is encrypted and never shared.',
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

  Widget _buildRequirementItem(String text, bool isMet) {
    return Row(
      children: [
        Icon(
          isMet ? Icons.check_rounded : Icons.circle_outlined,
          color: isMet ? AppColors.brandDarkGreen : AppColors.textMuted,
          size: isMet ? 17 : 15,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: AppTypography.bodySmall.copyWith(
              color: isMet ? AppColors.brandDarkGreen : AppColors.textMuted,
              fontWeight: isMet ? FontWeight.w500 : FontWeight.w400,
            ),
          ),
        ),
      ],
    );
  }
}
