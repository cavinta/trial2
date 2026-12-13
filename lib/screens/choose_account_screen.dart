import 'package:flutter/material.dart';
import '../models/registration_data.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../widgets/account_selection_card.dart';
import '../widgets/primary_button.dart';
import '../widgets/registration_nav_header.dart';

class ChooseAccountScreen extends StatelessWidget {
  final RegistrationData registrationData;
  final VoidCallback? onContinue;
  final VoidCallback? onBack;

  const ChooseAccountScreen({
    super.key,
    required this.registrationData,
    this.onContinue,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: registrationData,
      builder: (context, _) {
        final hasSelection = registrationData.hasAnyRole;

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
                    currentStep: 1,
                    onBack: onBack,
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
                        Text(
                          '01 / YOUR JOURNEY',
                          style: AppTypography.stepTag,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'How will you interact?',
                          style: AppTypography.screenHeadline,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Three roles to match where you are on your cycling journey.',
                          style: AppTypography.bodyMedium,
                        ),
                        const SizedBox(height: 22),

                        // Card 1: Aspirant (separated from Cyclist & Bicycle Fitter)
                        AccountSelectionCard(
                          key: const Key('role_card_aspirant'),
                          role: AccountRole.aspirant,
                          title: "I'm an Aspirant",
                          description:
                              'New to cycling or still exploring? Learn the basics, discover communities, and start your riding journey.',
                          isSelected: registrationData.hasAspirantRole,
                          onTap: () =>
                              registrationData.toggleRole(AccountRole.aspirant),
                        ),

                        // Separation space + subtle divider
                        Padding(
                          key: const Key('role_sections_divider'),
                          padding: const EdgeInsets.symmetric(vertical: 20),
                          child: const Divider(
                            height: 1,
                            color: AppColors.cardBorder,
                          ),
                        ),

                        // Multi-role disclaimer hint
                        Padding(
                          key: const Key('multi_role_hint'),
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.info_outline_rounded,
                                size: 15,
                                color: AppColors.brandDarkGreen,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'You can select both Cyclist and Bicycle Fitter.',
                                  style: AppTypography.helperText.copyWith(
                                    color: AppColors.brandDarkGreen,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Card 2: Cyclist
                        AccountSelectionCard(
                          key: const Key('role_card_cyclist'),
                          role: AccountRole.cyclist,
                          title: "I'm a Cyclist",
                          description:
                              'Find bicycles suited to your body measurements, comfort, and riding preferences.',
                          isSelected: registrationData.hasCyclistRole,
                          onTap: () =>
                              registrationData.toggleRole(AccountRole.cyclist),
                        ),
                        const SizedBox(height: 14),

                        // Card 3: Bicycle Fitter
                        AccountSelectionCard(
                          key: const Key('role_card_fitter'),
                          role: AccountRole.fitter,
                          title: "I'm a Bicycle Fitter",
                          description:
                              'Connect with cyclists and showcase your bicycle fitting expertise.',
                          isSelected: registrationData.hasFitterRole,
                          onTap: () =>
                              registrationData.toggleRole(AccountRole.fitter),
                        ),
                        const SizedBox(height: 24),

                        Text(
                          'You can update your preferences later.',
                          style: AppTypography.helperText,
                        ),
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
                        label: 'Continue',
                        isEnabled: hasSelection,
                        onPressed: hasSelection ? onContinue : null,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        !hasSelection
                            ? 'Choose an account type to continue'
                            : 'Selected: ${registrationData.selectedRolesSummary}',
                        textAlign: TextAlign.center,
                        style: AppTypography.helperText.copyWith(
                          color: !hasSelection
                              ? AppColors.textMuted
                              : AppColors.brandDarkGreen,
                          fontWeight: !hasSelection
                              ? FontWeight.w400
                              : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
