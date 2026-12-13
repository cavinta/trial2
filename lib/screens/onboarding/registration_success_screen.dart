import 'package:flutter/material.dart';
import '../../models/local_account.dart';
import '../../models/registration_data.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../widgets/aspirant_illustration.dart';
import '../../widgets/cyclist_fitter_illustration.dart';
import '../../widgets/cyclist_illustration.dart';
import '../../widgets/fitter_illustration.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/registration_nav_header.dart';

/// Registration Success Screen (Figma node 118-2845)
class RegistrationSuccessScreen extends StatelessWidget {
  final LocalAccount account;
  final VoidCallback onContinue;
  final VoidCallback? onBack;

  const RegistrationSuccessScreen({
    super.key,
    required this.account,
    required this.onContinue,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final isAspirant = account.isAspirantOnly;
    final isFitter = account.hasRole(AccountRole.fitter);
    final isMultiRole = account.isMultiRole;

    return Scaffold(
      backgroundColor: AppColors.screenBg,
      body: SafeArea(
        child: Column(
          children: [
            // Navigation Header & Step 4 of 6 Progress
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: RegistrationNavHeader(
                title: 'Create your account',
                currentStep: 4,
                onBack: onBack,
              ),
            ),
            const SizedBox(height: 12),

            // Scrollable Content Body
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 8),

                    // Dynamic Illustration based on registered Account Type
                    Center(
                      child: isMultiRole
                          ? CyclistFitterIllustration(
                              borderRadius: BorderRadius.circular(20),
                            )
                          : (isAspirant
                              ? AspirantIllustration(
                                  borderRadius: BorderRadius.circular(20),
                                )
                              : (isFitter
                                  ? FitterIllustration(
                                      borderRadius: BorderRadius.circular(20),
                                    )
                                  : CyclistIllustration(
                                      borderRadius: BorderRadius.circular(20),
                                    ))),
                    ),
                    const SizedBox(height: 22),

                    // "ACCOUNT CREATED" Pill Badge + optional Multi-Role badge
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        Container(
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
                                Icons.check_rounded,
                                size: 13,
                                color: AppColors.brandDarkGreen,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'ACCOUNT CREATED',
                                style: AppTypography.badgeText,
                              ),
                            ],
                          ),
                        ),
                        if (isMultiRole)
                          Container(
                            key: const Key(
                              'registration_success_multirole_badge',
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.brandDarkGreen,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              'CYCLIST + FITTER',
                              style: AppTypography.badgeText.copyWith(
                                color: Colors.white,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Main Headline
                    Text(
                      "You're Ready to Explore!",
                      style: AppTypography.screenHeadline.copyWith(
                        fontSize: 30,
                        height: 36 / 30,
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Description
                    Text(
                      'Your RideWise account has been\nsuccessfully created.',
                      style: AppTypography.bodyLarge,
                    ),
                    const SizedBox(height: 18),

                    // "Not Verified" Status Pill
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.badgeBg,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.verified_user_outlined,
                            size: 15,
                            color: AppColors.brandDarkGreen,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Not Verified',
                            style: AppTypography.helperText.copyWith(
                              color: AppColors.textMuted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Secondary Info Copy
                    Text(
                      'You can still enjoy RideWise! Verify your identity later to unlock additional features.',
                      style: AppTypography.bodyMedium,
                    ),
                    const SizedBox(height: 18),

                    // Settings Helper Note
                    Text(
                      'You can complete identity verification anytime in your account settings.',
                      style: AppTypography.helperText,
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),

            // Bottom Action Dock
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
              child: PrimaryButton(
                label: 'Continue',
                onPressed: onContinue,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
