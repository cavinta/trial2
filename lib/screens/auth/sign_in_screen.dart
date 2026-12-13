import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../models/local_account.dart';
import '../../services/auth_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/legal_document_sheet.dart';
import '../../widgets/primary_button.dart';
import 'email_verification_screen.dart';
import 'forgot_password_screen.dart';

class SignInScreen extends StatefulWidget {
  final AuthService? authService;
  final VoidCallback? onClose;
  final VoidCallback? onSignIn;
  final ValueChanged<LocalAccount>? onAuthenticated;
  final VoidCallback? onCreateAccount;
  final VoidCallback? onForgotPassword;
  final String? initialStatusMessage;
  final String? initialErrorMessage;

  const SignInScreen({
    super.key,
    this.authService,
    this.onClose,
    this.onSignIn,
    this.onAuthenticated,
    this.onCreateAccount,
    this.onForgotPassword,
    this.initialStatusMessage,
    this.initialErrorMessage,
  });

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  late final TapGestureRecognizer _termsTapRecognizer;
  late final TapGestureRecognizer _privacyTapRecognizer;

  late final AuthService _authService;
  late final bool _ownsAuthService;

  bool _obscurePassword = true;
  bool _rememberMe = false;
  bool _isSubmitting = false;

  String? _emailError;
  String? _passwordError;
  String? _authError;
  String? _statusMessage;
  String? _unverifiedEmail;

  @override
  void initState() {
    super.initState();
    _ownsAuthService = widget.authService == null;
    _authService = widget.authService ?? LocalAuthService();
    _statusMessage = widget.initialStatusMessage;
    _authError = widget.initialErrorMessage;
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
    _emailController.dispose();
    _passwordController.dispose();
    _termsTapRecognizer.dispose();
    _privacyTapRecognizer.dispose();
    if (_ownsAuthService) {
      _authService.dispose();
    }
    super.dispose();
  }

  void _handleClose() {
    FocusScope.of(context).unfocus();
    if (widget.onClose != null) {
      widget.onClose!();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  Future<void> _handleSignIn() async {
    FocusScope.of(context).unfocus();
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    final emailError = AuthValidation.validateEmail(email);
    final passwordError = password.isEmpty ? 'Password is required' : null;

    setState(() {
      _emailError = emailError;
      _passwordError = passwordError;
      _authError = null;
      _statusMessage = null;
      _unverifiedEmail = null;
    });

    if (emailError != null || passwordError != null) {
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    final result = await _authService.signIn(
      email: email,
      password: password,
      rememberMe: _rememberMe,
    );

    if (!mounted) return;
    setState(() {
      _isSubmitting = false;
    });

    if (!result.success || result.account == null) {
      setState(() {
        _unverifiedEmail =
            result.requiresEmailVerification ? result.pendingEmail : null;
        _authError = result.errorMessage ??
            'Invalid email or password. Please check your credentials and try again.';
      });
      return;
    }

    _passwordController.clear();
    widget.onAuthenticated?.call(result.account!);
    widget.onSignIn?.call();
  }

  Future<void> _handleVerifyPendingEmail() async {
    final pendingEmail = _unverifiedEmail;
    if (pendingEmail == null || pendingEmail.isEmpty) return;

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (verifyContext) => EmailVerificationScreen(
          email: pendingEmail,
          currentStep: 1,
          totalSteps: 1,
          onSessionStream: _authService.watchEmailConfirmation(
            email: pendingEmail,
          ),
          onCheckConfirmation: () => _authService.completeEmailConfirmation(
            email: pendingEmail,
            password: _passwordController.text,
            rememberMe: _rememberMe,
          ),
          onResendLink: () => _authService.resendEmailConfirmation(
            email: pendingEmail,
          ),
          onVerified: (verifiedAccount) {
            Navigator.of(verifyContext).pop();
            if (!mounted) return;
            _passwordController.clear();
            setState(() {
              _authError = null;
              _unverifiedEmail = null;
            });
            widget.onAuthenticated?.call(verifiedAccount);
            widget.onSignIn?.call();
          },
        ),
      ),
    );
  }

  void _handleCreateAccount() {
    FocusScope.of(context).unfocus();
    widget.onCreateAccount?.call();
  }

  Future<void> _handleForgotPassword() async {
    FocusScope.of(context).unfocus();
    if (widget.onForgotPassword != null) {
      widget.onForgotPassword!();
      return;
    }

    final resetEmail = await Navigator.of(context).push<String?>(
      MaterialPageRoute<String?>(
        builder: (_) => ForgotPasswordScreen(
          authService: _authService,
          initialEmail: _emailController.text.trim(),
        ),
      ),
    );

    if (!mounted || resetEmail == null || resetEmail.isEmpty) return;

    setState(() {
      _emailController.text = resetEmail;
      _passwordController.clear();
      _emailError = null;
      _passwordError = null;
      _authError = null;
      _statusMessage =
          'Password updated locally. Sign in with your new password.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.screenBg,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight,
                ),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 12),

                      // Top bar with Close (X) button on upper-right
                      Row(
                        children: [
                          const Spacer(),
                          Semantics(
                            label: 'Close',
                            button: true,
                            child: Material(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              child: InkWell(
                                key: const Key('sign_in_close_button'),
                                onTap: _handleClose,
                                borderRadius: BorderRadius.circular(14),
                                child: Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: AppColors.cardBorder,
                                    ),
                                  ),
                                  child: const Center(
                                    child: Icon(
                                      Icons.close_rounded,
                                      size: 20,
                                      color: AppColors.brandDarkGreen,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // "WELCOME BACK" label
                      Text(
                        'WELCOME BACK',
                        style: AppTypography.stepTag,
                      ),
                      const SizedBox(height: 10),

                      // "Sign in" heading
                      Text(
                        'Sign in',
                        style: AppTypography.screenHeadline,
                      ),
                      const SizedBox(height: 8),

                      // Description
                      Text(
                        'Pick up where you left off with your rides and bike fits.',
                        style: AppTypography.bodyMedium,
                      ),
                      const SizedBox(height: 28),

                      if (_statusMessage != null) ...[
                        Container(
                          key: const Key('sign_in_status_banner'),
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 18),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.badgeBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.brandDarkGreen
                                  .withValues(alpha: 0.25),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.check_circle_outline_rounded,
                                size: 18,
                                color: AppColors.brandDarkGreen,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _statusMessage!,
                                  style: AppTypography.bodySmall.copyWith(
                                    color: AppColors.brandDarkGreen,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      // Email address input field
                      CustomTextField(
                        key: const Key('sign_in_email_field'),
                        label: 'Email address',
                        hint: 'alex.morgan@example.com',
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        errorText: _emailError,
                        onChanged: (_) {
                          if (_emailError != null ||
                              _authError != null ||
                              _unverifiedEmail != null) {
                            setState(() {
                              _emailError = null;
                              _authError = null;
                              _unverifiedEmail = null;
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 16),

                      // Password input field with visibility toggle
                      CustomTextField(
                        key: const Key('sign_in_password_field'),
                        label: 'Password',
                        hint: '••••••••••••',
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        textInputAction: TextInputAction.done,
                        errorText: _passwordError,
                        onChanged: (_) {
                          if (_passwordError != null || _authError != null) {
                            setState(() {
                              _passwordError = null;
                              _authError = null;
                            });
                          }
                        },
                        suffixIcon: IconButton(
                          key: const Key('sign_in_password_visibility_toggle'),
                          tooltip: _obscurePassword
                              ? 'Show password'
                              : 'Hide password',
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
                      const SizedBox(height: 16),

                      // Remember me checkbox + Forgot password? action
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Semantics(
                              key: const Key('sign_in_remember_me_semantics'),
                              label: 'Remember me',
                              checked: _rememberMe,
                              button: true,
                              child: InkWell(
                                key: const Key('sign_in_remember_me'),
                                borderRadius: BorderRadius.circular(8),
                                onTap: () {
                                  setState(() {
                                    _rememberMe = !_rememberMe;
                                  });
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 4,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      AnimatedContainer(
                                        duration:
                                            const Duration(milliseconds: 160),
                                        width: 22,
                                        height: 22,
                                        decoration: BoxDecoration(
                                          color: _rememberMe
                                              ? AppColors.brandDarkGreen
                                              : Colors.white,
                                          borderRadius:
                                              BorderRadius.circular(6),
                                          border: Border.all(
                                            color: _rememberMe
                                                ? AppColors.brandDarkGreen
                                                : AppColors.radioBorder,
                                            width: 1.5,
                                          ),
                                        ),
                                        child: _rememberMe
                                            ? const Icon(
                                                Icons.check_rounded,
                                                size: 15,
                                                color: Colors.white,
                                              )
                                            : null,
                                      ),
                                      const SizedBox(width: 10),
                                      Flexible(
                                        child: Text(
                                          'Remember me',
                                          style:
                                              AppTypography.bodySmall.copyWith(
                                            color: AppColors.textDark,
                                            fontWeight: FontWeight.w500,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          InkWell(
                            key: const Key('sign_in_forgot_password_button'),
                            borderRadius: BorderRadius.circular(8),
                            onTap: _handleForgotPassword,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 4,
                                horizontal: 2,
                              ),
                              child: Text(
                                'Forgot password?',
                                style: AppTypography.linkText,
                              ),
                            ),
                          ),
                        ],
                      ),

                      if (_authError != null) ...[
                        const SizedBox(height: 18),
                        Container(
                          key: const Key('sign_in_error_banner'),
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
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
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
                                      _authError!,
                                      style: AppTypography.errorText,
                                    ),
                                  ),
                                ],
                              ),
                              if (_unverifiedEmail != null) ...[
                                const SizedBox(height: 8),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton(
                                    key: const Key(
                                      'sign_in_verify_email_button',
                                    ),
                                    onPressed: _handleVerifyPendingEmail,
                                    child: Text(
                                      'Verify email now',
                                      style: AppTypography.linkText,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 28),

                      // Primary Sign In button with arrow icon
                      PrimaryButton(
                        key: const Key('sign_in_submit_button'),
                        label: 'Sign In',
                        isLoading: _isSubmitting,
                        onPressed: _handleSignIn,
                      ),
                      const SizedBox(height: 12),

                      // Secondary Create a RideWise Account button
                      SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: OutlinedButton(
                          key: const Key('sign_in_create_account_button'),
                          onPressed: _handleCreateAccount,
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
                            'Create a RideWise Account',
                            style: AppTypography.buttonText.copyWith(
                              color: AppColors.brandDarkGreen,
                            ),
                          ),
                        ),
                      ),

                      const Spacer(),
                      const SizedBox(height: 24),

                      // Terms and Privacy Policy text at the bottom
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 20),
                          child: Text.rich(
                            TextSpan(
                              style: AppTypography.helperText,
                              children: [
                                const TextSpan(
                                  text: 'By signing in, you agree to our ',
                                ),
                                TextSpan(
                                  text: 'Terms of Service',
                                  recognizer: _termsTapRecognizer,
                                  style: AppTypography.helperText.copyWith(
                                    color: AppColors.brandDarkGreen,
                                    fontWeight: FontWeight.w700,
                                    decoration: TextDecoration.underline,
                                    decorationColor: AppColors.brandDarkGreen,
                                    decorationThickness: 1.4,
                                  ),
                                ),
                                const TextSpan(text: ' and '),
                                TextSpan(
                                  text: 'Privacy Policy',
                                  recognizer: _privacyTapRecognizer,
                                  style: AppTypography.helperText.copyWith(
                                    color: AppColors.brandDarkGreen,
                                    fontWeight: FontWeight.w700,
                                    decoration: TextDecoration.underline,
                                    decorationColor: AppColors.brandDarkGreen,
                                    decorationThickness: 1.4,
                                  ),
                                ),
                                const TextSpan(text: '.'),
                              ],
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
