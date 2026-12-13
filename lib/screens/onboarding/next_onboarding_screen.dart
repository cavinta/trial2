import 'package:flutter/material.dart';
import '../../models/local_account.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/registration_nav_header.dart';
import '../home/landing_screen.dart';

/// Next Onboarding Screen (Figma node 5-12075)
class NextOnboardingScreen extends StatelessWidget {
  final LocalAccount account;
  final VoidCallback? onBack;
  final VoidCallback? onContinue;

  const NextOnboardingScreen({
    super.key,
    required this.account,
    this.onBack,
    this.onContinue,
  });

  static const _OnboardingRoleContent _aspirantContent = _OnboardingRoleContent(
    stepTag: 'YOUR ASPIRANT JOURNEY',
    headline: 'Learn first. Ride when ready.',
    subtitle:
        "Explore cycling at your own pace.\nHere's what you can start with in RideWise.",
    steps: [
      _OnboardingStepItem(
        stepNumber: '01',
        title: 'Cycling basics',
        description:
            'Beginner-friendly guides on bike types, sizing, and riding comfort.',
      ),
      _OnboardingStepItem(
        stepNumber: '02',
        title: 'Riding communities',
        description:
            'Browse welcoming local groups and see how riders share routes and tips.',
      ),
      _OnboardingStepItem(
        stepNumber: '03',
        title: 'RideWise roles',
        description:
            'See how Cyclists and Bicycle Fitters use RideWise before taking your next step.',
      ),
    ],
    footerNote: 'Your registration is complete. Start exploring anytime.',
  );

  static const _OnboardingRoleContent _cyclistContent = _OnboardingRoleContent(
    stepTag: 'YOUR CYCLING PROFILE',
    headline: 'Better fit. Better rides.',
    subtitle:
        "The next step is getting to know how you ride.\nHere's what your profile will bring together.",
    steps: [
      _OnboardingStepItem(
        stepNumber: '01',
        title: 'Your body',
        description: 'Height, inseam and a comfortable riding position.',
      ),
      _OnboardingStepItem(
        stepNumber: '02',
        title: 'Your riding style',
        description: 'Everyday commutes, weekend adventures or both.',
      ),
      _OnboardingStepItem(
        stepNumber: '03',
        title: 'Your preferences',
        description: 'Comfort priorities, bicycle type and budget.',
      ),
    ],
    footerNote: 'Your registration is complete. Your profile is next.',
  );

  static const _OnboardingRoleContent _fitterContent = _OnboardingRoleContent(
    stepTag: 'YOUR FITTER WORKSPACE',
    headline: 'Share expertise. Elevate rides.',
    subtitle:
        "Your fitting workspace is ready to grow.\nHere's what your profile brings together.",
    steps: [
      _OnboardingStepItem(
        stepNumber: '01',
        title: 'Practice profile',
        description:
            'Your studio name, location, and fitting specializations.',
      ),
      _OnboardingStepItem(
        stepNumber: '02',
        title: 'Credentials & review',
        description:
            'Track verification status for your submitted certifications and documents.',
      ),
      _OnboardingStepItem(
        stepNumber: '03',
        title: 'Cyclist connections',
        description:
            'Engage with riders seeking ergonomic advice and professional bike fits.',
      ),
    ],
    footerNote: 'Your registration is complete. Your workspace is ready.',
  );

  static const _OnboardingRoleContent _multiRoleContent =
      _OnboardingRoleContent(
    stepTag: 'YOUR DUAL PROFILE',
    headline: 'Ride smarter. Fit better.',
    subtitle:
        "One account for both riding and fitting.\nHere's what your combined profile brings together.",
    steps: [
      _OnboardingStepItem(
        stepNumber: '01',
        title: 'Your riding profile',
        description: 'Body measurements, riding style, and bike preferences.',
      ),
      _OnboardingStepItem(
        stepNumber: '02',
        title: 'Your fitting practice',
        description:
            'Studio details, specializations, and credential verification status.',
      ),
      _OnboardingStepItem(
        stepNumber: '03',
        title: 'Community & connections',
        description:
            'Connect with fellow cyclists and riders looking for an expert fit.',
      ),
    ],
    footerNote: 'Your registration is complete. Both profiles are ready.',
  );

  _OnboardingRoleContent get _content {
    if (account.isMultiRole) return _multiRoleContent;
    if (account.isAspirantOnly) return _aspirantContent;
    if (account.isFitterOnly) return _fitterContent;
    return _cyclistContent;
  }

  @override
  Widget build(BuildContext context) {
    final content = _content;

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

                    Text(
                      content.stepTag,
                      style: AppTypography.stepTag,
                    ),
                    const SizedBox(height: 10),

                    Text(
                      content.headline,
                      style: AppTypography.screenHeadline,
                    ),
                    const SizedBox(height: 10),

                    Text(
                      content.subtitle,
                      style: AppTypography.bodyMedium,
                    ),
                    const SizedBox(height: 26),

                    for (var i = 0; i < content.steps.length; i++) ...[
                      _ProfileStepCard(
                        stepNumber: content.steps[i].stepNumber,
                        title: content.steps[i].title,
                        description: content.steps[i].description,
                      ),
                      if (i < content.steps.length - 1)
                        const SizedBox(height: 14),
                    ],
                    const SizedBox(height: 24),

                    Text(
                      content.footerNote,
                      style: AppTypography.helperText,
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),

            // Bottom Action Dock
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
              child: PrimaryButton(
                key: const Key('next_onboarding_continue_button'),
                label: 'Continue to the App',
                onPressed: onContinue ??
                    () {
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute<void>(
                          builder: (_) => Builder(
                            builder: (landingContext) => LandingScreen(
                              account: account,
                              onLogout: () {
                                Navigator.of(landingContext)
                                    .popUntil((route) => route.isFirst);
                              },
                            ),
                          ),
                        ),
                        (route) => route.isFirst,
                      );
                    },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingRoleContent {
  final String stepTag;
  final String headline;
  final String subtitle;
  final List<_OnboardingStepItem> steps;
  final String footerNote;

  const _OnboardingRoleContent({
    required this.stepTag,
    required this.headline,
    required this.subtitle,
    required this.steps,
    required this.footerNote,
  });
}

class _OnboardingStepItem {
  final String stepNumber;
  final String title;
  final String description;

  const _OnboardingStepItem({
    required this.stepNumber,
    required this.title,
    required this.description,
  });
}

class _ProfileStepCard extends StatelessWidget {
  final String stepNumber;
  final String title;
  final String description;

  const _ProfileStepCard({
    required this.stepNumber,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              stepNumber,
              style: AppTypography.navTitle.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.cardTitle.copyWith(
                    fontSize: 17,
                    height: 23 / 17,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  description,
                  style: AppTypography.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
