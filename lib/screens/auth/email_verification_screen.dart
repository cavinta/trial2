import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/auth_models.dart';
import '../../models/local_account.dart';
import '../../services/account_repository.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/registration_nav_header.dart';

typedef CheckEmailConfirmationCallback = Future<AuthResult> Function();
typedef ResendConfirmationLinkCallback = Future<void> Function();

class EmailVerificationScreen extends StatefulWidget {
  final String email;
  final Stream<LocalAccount>? onSessionStream;
  final CheckEmailConfirmationCallback onCheckConfirmation;
  final ResendConfirmationLinkCallback onResendLink;
  final ValueChanged<LocalAccount> onVerified;
  final VoidCallback? onBack;
  final int currentStep;
  final int totalSteps;

  const EmailVerificationScreen({
    super.key,
    required this.email,
    this.onSessionStream,
    required this.onCheckConfirmation,
    required this.onResendLink,
    required this.onVerified,
    this.onBack,
    this.currentStep = 3,
    this.totalSteps = 6,
  });

  @override
  State<EmailVerificationScreen> createState() =>
      _EmailVerificationScreenState();
}

class _EmailVerificationScreenState extends State<EmailVerificationScreen> {
  StreamSubscription<LocalAccount>? _sessionSubscription;
  bool _isChecking = false;
  bool _isResending = false;
  bool _completed = false;
  String? _bannerError;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _sessionSubscription = widget.onSessionStream?.listen(
      (account) {
        if (!mounted || _completed) return;
        _completed = true;
        widget.onVerified(account);
      },
      onError: (Object error) {
        if (!mounted || _completed) return;
        setState(() {
          _bannerError = error is AccountRepositoryException
              ? error.message
              : error.toString();
        });
      },
    );
  }

  @override
  void dispose() {
    _sessionSubscription?.cancel();
    super.dispose();
  }

  Future<void> _handleCheckConfirmation() async {
    if (_isChecking || _completed) return;
    FocusScope.of(context).unfocus();

    setState(() {
      _isChecking = true;
      _bannerError = null;
      _statusMessage = null;
    });

    final result = await widget.onCheckConfirmation();
    if (!mounted || _completed) return;

    setState(() {
      _isChecking = false;
    });

    if (!result.success || result.account == null) {
      setState(() {
        _bannerError = result.errorMessage ??
            'Your email is not confirmed yet. Tap the confirmation link in your inbox and try again.';
      });
      return;
    }

    _completed = true;
    widget.onVerified(result.account!);
  }

  Future<void> _handleResend() async {
    if (_isResending || _isChecking || _completed) return;
    FocusScope.of(context).unfocus();

    setState(() {
      _isResending = true;
      _bannerError = null;
      _statusMessage = null;
    });

    try {
      await widget.onResendLink();
      if (!mounted) return;
      setState(() {
        _statusMessage =
            'A new confirmation link has been sent to ${widget.email}.';
      });
    } on AccountRepositoryException catch (e) {
      if (!mounted) return;
      setState(() {
        _bannerError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _bannerError =
            'Could not resend confirmation email. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isResending = false;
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
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: RegistrationNavHeader(
                title: 'Confirm your email',
                currentStep: widget.currentStep,
                totalSteps: widget.totalSteps,
                onBack: widget.onBack ?? () => Navigator.of(context).maybePop(),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 10),
                    Text(
                      'EMAIL CONFIRMATION',
                      style: AppTypography.stepTag,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Check your inbox',
                      style: AppTypography.screenHeadline,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'We sent a confirmation link to ${widget.email}. Open your email and tap the link to activate your RideWise account.',
                      style: AppTypography.bodyMedium,
                    ),
                    const SizedBox(height: 22),
                    Container(
                      key: const Key('email_verification_link_card'),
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
                                  'Tap the confirmation link',
                                  style: AppTypography.cardTitle,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'If you open the link on this phone, RideWise will continue automatically. '
                                  'If you confirm from another device, tap the button below.',
                                  style: AppTypography.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_statusMessage != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        key: const Key('email_verification_status_banner'),
                        width: double.infinity,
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
                              Icons.mark_email_read_outlined,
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
                    if (_bannerError != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        key: const Key('email_verification_error_banner'),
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
                                _bannerError!,
                                style: AppTypography.errorText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        key: const Key('email_verification_resend_button'),
                        onPressed:
                            (_isResending || _isChecking) ? null : _handleResend,
                        child: Text(
                          _isResending
                              ? 'Sending...'
                              : 'Resend confirmation email',
                          style: AppTypography.linkText,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
              child: PrimaryButton(
                key: const Key('email_verification_submit_button'),
                label: "I've confirmed my email",
                isLoading: _isChecking,
                onPressed: _handleCheckConfirmation,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
