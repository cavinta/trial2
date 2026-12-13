import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/registration_nav_header.dart';

enum _ForgotPasswordStep {
  identify,
  verifyCode,
  setNewPassword,
  completed,
}

class ForgotPasswordScreen extends StatefulWidget {
  final AuthService authService;
  final String? initialEmail;

  const ForgotPasswordScreen({
    super.key,
    required this.authService,
    this.initialEmail,
  });

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  late final TextEditingController _emailController;
  final TextEditingController _codeController = TextEditingController();
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  _ForgotPasswordStep _step = _ForgotPasswordStep.identify;
  bool _isLoading = false;
  bool _obscureNewPassword = true;
  bool _obscureConfirmPassword = true;
  bool _hasAttemptedPasswordSubmit = false;

  String? _emailError;
  String? _codeError;
  String? _bannerError;

  String? _activeRecoveryEmail;
  String? _developmentRecoveryCode;
  int _maxAttempts = LocalAuthService.maxRecoveryAttempts;
  bool _challengeLockedOrExpired = false;
  StreamSubscription<bool>? _recoveryLinkSubscription;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail ?? '');
    _recoveryLinkSubscription =
        widget.authService.onPasswordRecoveryReady.listen((ready) {
      if (!mounted || !ready) return;
      if (_step == _ForgotPasswordStep.verifyCode) {
        setState(() {
          _bannerError = null;
          _codeError = null;
          _hasAttemptedPasswordSubmit = false;
          _newPasswordController.clear();
          _confirmPasswordController.clear();
          _step = _ForgotPasswordStep.setNewPassword;
        });
      }
    });
  }

  @override
  void dispose() {
    _recoveryLinkSubscription?.cancel();
    _emailController.dispose();
    _codeController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  int get _headerStep {
    switch (_step) {
      case _ForgotPasswordStep.identify:
        return 1;
      case _ForgotPasswordStep.verifyCode:
        return 2;
      case _ForgotPasswordStep.setNewPassword:
      case _ForgotPasswordStep.completed:
        return 3;
    }
  }

  String get _newPassword => _newPasswordController.text;
  String get _confirmPassword => _confirmPasswordController.text;

  bool get _hasMinLength => AuthValidation.hasMinLength(_newPassword);
  bool get _hasUpperLower => AuthValidation.hasUpperAndLower(_newPassword);
  bool get _hasNumberSpecial =>
      AuthValidation.hasNumberAndSpecial(_newPassword);
  bool get _allRequirementsMet =>
      AuthValidation.meetsPasswordPolicy(_newPassword);
  bool get _passwordsMatch =>
      _confirmPassword.isNotEmpty && _newPassword == _confirmPassword;

  int get _strengthScore {
    if (_newPassword.isEmpty) return 0;
    var met = 0;
    if (_hasMinLength) met++;
    if (_hasUpperLower) met++;
    if (_hasNumberSpecial) met++;
    if (met == 0) return 1;
    if (met < 3) return met;
    return _newPassword.length >= 16 ? 4 : 3;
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

  String? get _newPasswordError {
    if (!_hasAttemptedPasswordSubmit) return null;
    return AuthValidation.validateNewPassword(_newPassword);
  }

  String? get _confirmPasswordError {
    if (_confirmPassword.isEmpty) {
      return _hasAttemptedPasswordSubmit
          ? 'Please confirm your password'
          : null;
    }
    if (_newPassword != _confirmPassword) {
      return 'Passwords do not match';
    }
    return null;
  }

  Future<void> _handleIdentifyAccount() async {
    FocusScope.of(context).unfocus();
    final email = _emailController.text.trim();
    final emailValidation = AuthValidation.validateEmail(email);

    setState(() {
      _emailError = emailValidation;
      _bannerError = null;
    });

    if (emailValidation != null) return;

    setState(() {
      _isLoading = true;
    });

    final result = await widget.authService.startLocalPasswordRecovery(
      email: email,
    );

    if (!mounted) return;
    setState(() {
      _isLoading = false;
    });

    if (!result.success) {
      setState(() {
        _bannerError = result.errorMessage ??
            'No local account was found for that email address.';
      });
      return;
    }

    setState(() {
      _activeRecoveryEmail = result.normalizedEmail ?? email.toLowerCase();
      _developmentRecoveryCode = result.developmentRecoveryCode;
      _maxAttempts = result.maxAttempts;
      _challengeLockedOrExpired = false;
      _codeController.clear();
      _codeError = null;
      _bannerError = null;
      _step = _ForgotPasswordStep.verifyCode;
    });
  }

  Future<void> _handleRegenerateCode() async {
    final email = _activeRecoveryEmail ?? _emailController.text.trim();
    setState(() {
      _isLoading = true;
      _bannerError = null;
      _codeError = null;
    });

    final result = await widget.authService.startLocalPasswordRecovery(
      email: email,
    );

    if (!mounted) return;
    setState(() {
      _isLoading = false;
    });

    if (!result.success) {
      setState(() {
        _bannerError =
            result.errorMessage ?? 'Unable to generate a new recovery code.';
      });
      return;
    }

    setState(() {
      _developmentRecoveryCode = result.developmentRecoveryCode;
      _maxAttempts = result.maxAttempts;
      _challengeLockedOrExpired = false;
      _codeController.clear();
      _codeError = null;
      _bannerError = null;
    });
  }

  Future<void> _handleVerifyCode() async {
    FocusScope.of(context).unfocus();
    if (!_isLocalMode && _developmentRecoveryCode == null) {
      setState(() {
        _isLoading = true;
        _bannerError = null;
      });
      final hasSession =
          await widget.authService.hasActivePasswordRecoverySession();
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
      if (!hasSession) {
        setState(() {
          _bannerError =
              'No active recovery session detected yet. Open your email on this device and tap the reset link first.';
        });
        return;
      }
      setState(() {
        _bannerError = null;
        _codeError = null;
        _hasAttemptedPasswordSubmit = false;
        _newPasswordController.clear();
        _confirmPasswordController.clear();
        _step = _ForgotPasswordStep.setNewPassword;
      });
      return;
    }

    final code = _codeController.text.trim();
    if (code.isEmpty) {
      setState(() {
        _codeError = 'Recovery code is required';
        _bannerError = null;
      });
      return;
    }

    final email = _activeRecoveryEmail ?? _emailController.text.trim();
    setState(() {
      _isLoading = true;
      _codeError = null;
      _bannerError = null;
    });

    final result = await widget.authService.verifyRecoveryCode(
      email: email,
      code: code,
    );

    if (!mounted) return;
    setState(() {
      _isLoading = false;
    });

    if (!result.success) {
      setState(() {
        _bannerError = result.errorMessage ?? 'Recovery verification failed.';
        _challengeLockedOrExpired = result.isExpired || result.isLockedOut;
      });
      return;
    }

    setState(() {
      _bannerError = null;
      _codeError = null;
      _hasAttemptedPasswordSubmit = false;
      _newPasswordController.clear();
      _confirmPasswordController.clear();
      _step = _ForgotPasswordStep.setNewPassword;
    });
  }

  Future<void> _handleResetPassword() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _hasAttemptedPasswordSubmit = true;
      _bannerError = null;
    });

    if (!_allRequirementsMet || !_passwordsMatch) return;

    final email = _activeRecoveryEmail ?? _emailController.text.trim();
    setState(() {
      _isLoading = true;
    });

    final result = await widget.authService.resetPassword(
      email: email,
      newPassword: _newPassword,
      confirmPassword: _confirmPassword,
    );

    if (!mounted) return;
    setState(() {
      _isLoading = false;
    });

    if (!result.success) {
      setState(() {
        _bannerError = result.errorMessage ??
            'Could not update your password locally. Please try again.';
      });
      return;
    }

    setState(() {
      _bannerError = null;
      _developmentRecoveryCode = null;
      _step = _ForgotPasswordStep.completed;
    });
  }

  void _handleBack() {
    if (_isLoading) return;
    FocusScope.of(context).unfocus();
    switch (_step) {
      case _ForgotPasswordStep.identify:
      case _ForgotPasswordStep.completed:
        Navigator.of(context).pop(
          _step == _ForgotPasswordStep.completed ? _activeRecoveryEmail : null,
        );
        break;
      case _ForgotPasswordStep.verifyCode:
        setState(() {
          _bannerError = null;
          _codeError = null;
          _developmentRecoveryCode = null;
          _step = _ForgotPasswordStep.identify;
        });
        break;
      case _ForgotPasswordStep.setNewPassword:
        setState(() {
          _bannerError = null;
          _step = _ForgotPasswordStep.verifyCode;
        });
        break;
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
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: RegistrationNavHeader(
                title: 'Password recovery',
                currentStep: _headerStep,
                totalSteps: 3,
                onBack: _handleBack,
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: _buildStepBody(),
              ),
            ),
            _buildBottomDock(),
          ],
        ),
      ),
    );
  }

  Widget _buildStepBody() {
    switch (_step) {
      case _ForgotPasswordStep.identify:
        return _buildIdentifyBody();
      case _ForgotPasswordStep.verifyCode:
        return _buildVerifyCodeBody();
      case _ForgotPasswordStep.setNewPassword:
        return _buildNewPasswordBody();
      case _ForgotPasswordStep.completed:
        return _buildCompletedBody();
    }
  }

  bool get _isLocalMode => widget.authService is LocalAuthService;

  Widget _buildIdentifyBody() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 10),
        Text(
          'PASSWORD RECOVERY · 1 OF 3',
          style: AppTypography.stepTag,
        ),
        const SizedBox(height: 12),
        Text(
          'Reset your password',
          style: AppTypography.screenHeadline,
        ),
        const SizedBox(height: 10),
        Text(
          _isLocalMode
              ? 'Enter the email address for your locally registered RideWise account.'
              : 'Enter the email address associated with your RideWise account to receive a password reset link.',
          style: AppTypography.bodyMedium,
        ),
        const SizedBox(height: 24),
        CustomTextField(
          key: const Key('forgot_email_field'),
          label: 'Email address',
          hint: 'alex.morgan@example.com',
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          errorText: _emailError,
          onChanged: (_) {
            if (_emailError != null || _bannerError != null) {
              setState(() {
                _emailError = null;
                _bannerError = null;
              });
            }
          },
        ),
        if (_bannerError != null) ...[
          const SizedBox(height: 16),
          _ErrorBanner(message: _bannerError!),
        ],
        if (_isLocalMode) ...[
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.badgeBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              'RideWise is running offline without Supabase or email delivery. '
              'The next step uses a local development-only recovery flow.',
              style: AppTypography.helperText,
            ),
          ),
        ],
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildVerifyCodeBody() {
    final hasLocalCode = _developmentRecoveryCode != null;
    final isLinkFlow = !_isLocalMode && !hasLocalCode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 10),
        Text(
          hasLocalCode ? 'LOCAL RECOVERY · 2 OF 3' : 'PASSWORD RECOVERY · 2 OF 3',
          style: AppTypography.stepTag,
        ),
        const SizedBox(height: 12),
        Text(
          hasLocalCode ? 'Verify local recovery' : 'Check your email',
          style: AppTypography.screenHeadline,
        ),
        const SizedBox(height: 10),
        Text(
          hasLocalCode
              ? 'Enter the one-time local recovery code generated for ${_activeRecoveryEmail ?? 'your account'}.'
              : 'We sent a password reset link to ${_activeRecoveryEmail ?? 'your email address'}.',
          style: AppTypography.bodyMedium,
        ),
        const SizedBox(height: 18),
        if (hasLocalCode)
          Container(
            key: const Key('forgot_dev_disclaimer_card'),
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.badgeBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.brandDarkGreen.withValues(alpha: 0.2),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'DEVELOPMENT-ONLY LOCAL RECOVERY',
                  style: AppTypography.badgeText.copyWith(letterSpacing: 0.6),
                ),
                const SizedBox(height: 6),
                Text(
                  'No email or OTP was sent. Because no external email channel is connected yet, '
                  'this local recovery step does not verify ownership of the email address.',
                  style: AppTypography.bodySmall,
                ),
              ],
            ),
          ),
        if (_developmentRecoveryCode != null) ...[
          const SizedBox(height: 14),
          Container(
            key: const Key('forgot_generated_code_card'),
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'LOCAL ONE-TIME RECOVERY CODE',
                  style: AppTypography.stepTag,
                ),
                const SizedBox(height: 8),
                SelectableText(
                  _developmentRecoveryCode!,
                  key: const Key('forgot_generated_code_text'),
                  style: AppTypography.screenHeadline.copyWith(
                    letterSpacing: 4.0,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Valid for 5 minutes · Up to $_maxAttempts verification attempts.',
                  style: AppTypography.helperText,
                ),
              ],
            ),
          ),
        ],
        if (isLinkFlow) ...[
          Container(
            key: const Key('forgot_link_instructions_card'),
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.badgeBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.mark_email_unread_outlined,
                    size: 20,
                    color: AppColors.brandDarkGreen,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tap the reset link on this device',
                        style: AppTypography.cardTitle,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Opening the link in your email will bring you straight into RideWise to set a new password.',
                        style: AppTypography.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ] else ...[
          const SizedBox(height: 18),
          CustomTextField(
            key: const Key('forgot_code_field'),
            label: 'Recovery code',
            hint: 'Enter 6-digit code',
            controller: _codeController,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            errorText: _codeError,
            onChanged: (_) {
              if (_codeError != null || _bannerError != null) {
                setState(() {
                  _codeError = null;
                  _bannerError = null;
                });
              }
            },
          ),
        ],
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            key: const Key('forgot_regenerate_code_button'),
            onPressed: _isLoading ? null : _handleRegenerateCode,
            child: Text(
              _isLocalMode
                  ? 'Generate new recovery code'
                  : 'Resend reset link',
              style: AppTypography.linkText,
            ),
          ),
        ),
        if (_bannerError != null) ...[
          const SizedBox(height: 8),
          _ErrorBanner(message: _bannerError!),
        ],
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildNewPasswordBody() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 10),
        Text(
          'NEW PASSWORD · 3 OF 3',
          style: AppTypography.stepTag,
        ),
        const SizedBox(height: 12),
        Text(
          'Create a new password',
          style: AppTypography.screenHeadline,
        ),
        const SizedBox(height: 8),
        Text(
          'Set a new password for ${_activeRecoveryEmail ?? 'your account'}.',
          style: AppTypography.bodyMedium,
        ),
        const SizedBox(height: 22),
        CustomTextField(
          key: const Key('forgot_new_password_field'),
          label: 'New password',
          hint: '••••••••••••',
          controller: _newPasswordController,
          obscureText: _obscureNewPassword,
          textInputAction: TextInputAction.next,
          errorText: _newPasswordError,
          onChanged: (_) {
            setState(() {
              _bannerError = null;
            });
          },
          suffixIcon: IconButton(
            key: const Key('forgot_new_password_toggle'),
            icon: Icon(
              _obscureNewPassword
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              color: AppColors.textMuted,
              size: 20,
            ),
            onPressed: () {
              setState(() {
                _obscureNewPassword = !_obscureNewPassword;
              });
            },
          ),
        ),
        const SizedBox(height: 10),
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
            fontWeight:
                _strengthScore > 0 ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
        const SizedBox(height: 16),
        CustomTextField(
          key: const Key('forgot_confirm_password_field'),
          label: 'Confirm new password',
          hint: '••••••••••••',
          controller: _confirmPasswordController,
          obscureText: _obscureConfirmPassword,
          textInputAction: TextInputAction.done,
          errorText: _confirmPasswordError,
          onChanged: (_) {
            setState(() {
              _bannerError = null;
            });
          },
          suffixIcon: IconButton(
            key: const Key('forgot_confirm_password_toggle'),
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
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.badgeBg,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              _RequirementRow('At least 12 characters', _hasMinLength),
              const SizedBox(height: 10),
              _RequirementRow(
                'Uppercase and lowercase letters',
                _hasUpperLower,
              ),
              const SizedBox(height: 10),
              _RequirementRow(
                'A number and a special character',
                _hasNumberSpecial,
              ),
            ],
          ),
        ),
        if (_bannerError != null) ...[
          const SizedBox(height: 16),
          _ErrorBanner(message: _bannerError!),
        ],
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildCompletedBody() {
    return Column(
      key: const Key('forgot_success_view'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: AppColors.badgeBg,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.check_rounded,
                size: 14,
                color: AppColors.brandDarkGreen,
              ),
              const SizedBox(width: 6),
              Text(
                'PASSWORD UPDATED',
                style: AppTypography.badgeText,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Password reset complete',
          style: AppTypography.screenHeadline,
        ),
        const SizedBox(height: 10),
        Text(
          _isLocalMode
              ? 'Your new password has been saved locally and any previous sessions for this account have been signed out.'
              : 'Your new password has been saved and previous sessions have been signed out.',
          style: AppTypography.bodyLarge,
        ),
        const SizedBox(height: 20),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Text(
            'Return to Sign In and use your new password. Your profile details and previous account data remain intact.',
            style: AppTypography.bodySmall,
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildBottomDock() {
    switch (_step) {
      case _ForgotPasswordStep.identify:
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: PrimaryButton(
            key: const Key('forgot_identify_button'),
            label: 'Continue',
            isLoading: _isLoading,
            onPressed: _handleIdentifyAccount,
          ),
        );
      case _ForgotPasswordStep.verifyCode:
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: PrimaryButton(
            key: const Key('forgot_verify_code_button'),
            label: (_isLocalMode || _developmentRecoveryCode != null)
                ? 'Verify Recovery Code'
                : "I've opened the reset link",
            isEnabled: !_challengeLockedOrExpired,
            isLoading: _isLoading,
            onPressed: _challengeLockedOrExpired ? null : _handleVerifyCode,
          ),
        );
      case _ForgotPasswordStep.setNewPassword:
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: PrimaryButton(
            key: const Key('forgot_reset_password_button'),
            label: 'Reset Password',
            isLoading: _isLoading,
            onPressed: _handleResetPassword,
          ),
        );
      case _ForgotPasswordStep.completed:
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: PrimaryButton(
            key: const Key('forgot_back_to_signin_button'),
            label: 'Back to Sign In',
            onPressed: () {
              Navigator.of(context).pop(_activeRecoveryEmail);
            },
          ),
        );
    }
  }
}

class _RequirementRow extends StatelessWidget {
  final String text;
  final bool isMet;

  const _RequirementRow(this.text, this.isMet);

  @override
  Widget build(BuildContext context) {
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

class _ErrorBanner extends StatelessWidget {
  final String message;

  const _ErrorBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('forgot_error_banner'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
              message,
              style: AppTypography.errorText,
            ),
          ),
        ],
      ),
    );
  }
}
