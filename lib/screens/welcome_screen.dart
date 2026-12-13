import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../widgets/cyclist_illustration.dart';
import '../widgets/primary_button.dart';

class WelcomeScreen extends StatelessWidget {
  final VoidCallback? onGetStarted;
  final VoidCallback? onSignIn;

  const WelcomeScreen({
    super.key,
    this.onGetStarted,
    this.onSignIn,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.screenBg,
      body: SafeArea(
        child: Column(
          children: [
            // Navigation / Brand Bar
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
                        'MADE FOR YOU',
                        style: AppTypography.badgeText,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Scrollable Content Body
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 8),
                    const Center(
                      child: CyclistIllustration(),
                    ),
                    const SizedBox(height: 24),

                    // "YOUR RIDE, REFINED" Chip
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.badgeBg,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Text(
                        'YOUR RIDE, REFINED',
                        style: AppTypography.badgeText,
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Main Headline (Manrope 34px)
                    Text(
                      'Find the Right Bike.\nRide with Comfort.',
                      style: AppTypography.welcomeHeadline,
                    ),
                    const SizedBox(height: 14),

                    // Supporting Description (Inter 16px)
                    Text(
                      'Discover bicycles that match your body, riding style, and preferences.',
                      style: AppTypography.bodyLarge,
                    ),
                    const SizedBox(height: 32),

                    // Step Tracker
                    Text(
                      '01  /  BODY       02  /  STYLE       03  /  COMFORT',
                      style: AppTypography.stepTracker,
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),

            // Action Dock (Bottom pinned)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PrimaryButton(
                    label: 'Get Started',
                    onPressed: onGetStarted,
                  ),
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: onSignIn,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: Text(
                        'Already Have an Account? Sign In',
                        style: AppTypography.linkText,
                        textAlign: TextAlign.center,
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
