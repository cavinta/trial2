import 'package:flutter/material.dart';
import '../../models/local_account.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../widgets/cyclist_fitter_illustration.dart';
import '../../widgets/fitter_illustration.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/registration_nav_header.dart';

/// Bicycle Fitter Submission Success Screen (Figma node 5-12070)
class ProfessionalSubmissionSuccessScreen extends StatelessWidget {
  final LocalAccount account;
  final VoidCallback onExploreApp;
  final VoidCallback? onBack;

  const ProfessionalSubmissionSuccessScreen({
    super.key,
    required this.account,
    required this.onExploreApp,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.screenBg,
      body: SafeArea(
        child: Column(
          children: [
            // Navigation Header & Full 6-step Progress
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: RegistrationNavHeader(
                title: 'Create your account',
                currentStep: 6,
                totalSteps: 6,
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
                    const SizedBox(height: 12),

                    // Fitter illustration with circular check badge
                    Center(
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          SizedBox(
                            width: 240,
                            child: account.isMultiRole
                                ? CyclistFitterIllustration(
                                    borderRadius: BorderRadius.circular(20),
                                  )
                                : FitterIllustration(
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                          ),
                          Positioned(
                            right: -10,
                            bottom: -10,
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: const BoxDecoration(
                                color: AppColors.brandDarkGreen,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.check_rounded,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),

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
                      'Your RideWise account has been successfully created.',
                      style: AppTypography.bodyLarge,
                    ),
                    const SizedBox(height: 24),

                    // Combined Personal Identity + Professional Credentials Card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 20,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.cardBorder),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Personal identity',
                                  style: AppTypography.inputLabel.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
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
                            ],
                          ),
                          const SizedBox(height: 18),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Professional credentials',
                                  style: AppTypography.inputLabel.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFAF0D7),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.access_time_rounded,
                                      size: 15,
                                      color: Color(0xFF8C6214),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Pending',
                                      style: AppTypography.helperText.copyWith(
                                        color: const Color(0xFF8C6214),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),

                    Text(
                      'You can still enjoy RideWise! Verify your identity later to unlock additional features.',
                      style: AppTypography.bodyMedium,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Professional credentials are under review.',
                      style: AppTypography.bodyMedium,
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
                key: const Key('pro_explore_app_button'),
                label: 'Explore the App',
                onPressed: onExploreApp,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
