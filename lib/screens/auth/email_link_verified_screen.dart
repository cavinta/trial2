import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../widgets/primary_button.dart';

class EmailLinkVerifiedScreen extends StatelessWidget {
  final String? email;
  final VoidCallback? onContinue;
  final String buttonLabel;

  const EmailLinkVerifiedScreen({
    super.key,
    this.email,
    this.onContinue,
    this.buttonLabel = 'Continue in RideWise',
  });

  @override
  Widget build(BuildContext context) {
    final trimmedEmail = email?.trim();
    final hasEmail = trimmedEmail != null && trimmedEmail.isNotEmpty;

    return Scaffold(
      backgroundColor: AppColors.screenBg,
      body: SafeArea(
        child: Column(
          children: [
            // Brand Header
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 8),
              child: SizedBox(
                height: 44,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.brandDarkGreen,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.all(5),
                      child: SvgPicture.asset(
                        'assets/svg/ridewise_logo_mark.svg',
                        width: 26,
                        height: 26,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'RideWise',
                      style: AppTypography.wordmark,
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.badgeBg,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        'VERIFIED',
                        style: AppTypography.badgeText,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Scrollable Body
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 28),

                    // Verification Badge Illustration
                    Center(
                      child: Container(
                        key: const Key('email_link_verified_icon'),
                        width: 96,
                        height: 96,
                        decoration: BoxDecoration(
                          color: AppColors.badgeBg,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.brandDarkGreen
                                .withValues(alpha: 0.14),
                            width: 1.5,
                          ),
                        ),
                        child: Center(
                          child: Container(
                            width: 64,
                            height: 64,
                            decoration: const BoxDecoration(
                              color: AppColors.brandDarkGreen,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.check_rounded,
                              color: Colors.white,
                              size: 34,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),

                    // Pill Badge
                    Container(
                      key: const Key('email_link_verified_badge'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.badgeBg,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.mark_email_read_outlined,
                            size: 14,
                            color: AppColors.brandDarkGreen,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'EMAIL VERIFIED',
                            style: AppTypography.badgeText,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Headline
                    Text(
                      'Your email has been verified!',
                      style: AppTypography.screenHeadline.copyWith(
                        fontSize: 30,
                        height: 36 / 30,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Supporting Description
                    Text(
                      hasEmail
                          ? 'Your email ($trimmedEmail) is now confirmed. Please go back to the RideWise app to continue.'
                          : 'Your RideWise account email is now confirmed. Please go back to the RideWise app to continue.',
                      style: AppTypography.bodyLarge,
                    ),
                    const SizedBox(height: 24),

                    // Instruction Card
                    Container(
                      key: const Key('email_link_verified_card'),
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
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
                              Icons.phone_android_rounded,
                              size: 20,
                              color: AppColors.brandDarkGreen,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Go back to the app',
                                  style: AppTypography.cardTitle.copyWith(
                                    fontSize: 17,
                                    height: 23 / 17,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'You can close this page and return to the RideWise app where you started signing up. '
                                  'If the app is still open, it will continue automatically—or tap "I\'ve confirmed my email" to proceed.',
                                  style: AppTypography.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),

            // Bottom Action Dock
            if (onContinue != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                child: PrimaryButton(
                  key: const Key('email_link_verified_continue_button'),
                  label: buttonLabel,
                  onPressed: onContinue,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
