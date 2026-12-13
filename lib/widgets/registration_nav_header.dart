import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

class RegistrationNavHeader extends StatelessWidget {
  final String title;
  final int currentStep; // 1 to totalSteps
  final int totalSteps;
  final VoidCallback? onBack;

  const RegistrationNavHeader({
    super.key,
    required this.title,
    required this.currentStep,
    this.totalSteps = 6,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final clampedStep = currentStep.clamp(0, totalSteps);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 8),
        SizedBox(
          height: 44,
          child: Row(
            children: [
              Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  onTap: onBack ?? () => Navigator.of(context).maybePop(),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.cardBorder),
                    ),
                    child: Center(
                      child: SvgPicture.asset(
                        'assets/svg/back_icon.svg',
                        width: 20,
                        height: 20,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 29),
              Expanded(
                child: Text(
                  title,
                  style: AppTypography.navTitle,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: List.generate(totalSteps, (index) {
            final isActive = index < clampedStep;
            return Expanded(
              child: AnimatedContainer(
                key: Key(
                  'registration_progress_bar_${index + 1}_${isActive ? 'active' : 'inactive'}',
                ),
                duration: const Duration(milliseconds: 200),
                margin: EdgeInsets.only(
                  right: index < totalSteps - 1 ? 6.0 : 0.0,
                ),
                height: 5,
                decoration: BoxDecoration(
                  color: isActive
                      ? AppColors.brandDarkGreen
                      : AppColors.stepInactiveBg,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }
}
