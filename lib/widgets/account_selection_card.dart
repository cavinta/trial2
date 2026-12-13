import 'package:flutter/material.dart';
import '../models/registration_data.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'aspirant_illustration.dart';
import 'cyclist_illustration.dart';
import 'fitter_illustration.dart';

class AccountSelectionCard extends StatelessWidget {
  final AccountRole role;
  final String title;
  final String description;
  final bool isSelected;
  final VoidCallback onTap;
  final String? badgeText;

  const AccountSelectionCard({
    super.key,
    required this.role,
    required this.title,
    required this.description,
    required this.isSelected,
    required this.onTap,
    this.badgeText,
  });

  Widget _buildIllustration() {
    final borderColor =
        isSelected ? AppColors.brandDarkGreen : AppColors.cardBorder;
    final borderWidth = isSelected ? 2.0 : 1.5;

    switch (role) {
      case AccountRole.aspirant:
        return AspirantIllustration(
          width: 100,
          height: 76,
          borderRadius: BorderRadius.circular(10),
          borderColor: borderColor,
          borderWidth: borderWidth,
        );
      case AccountRole.cyclist:
        return CyclistIllustration(
          width: 100,
          height: 76,
          borderRadius: BorderRadius.circular(10),
          borderColor: borderColor,
          borderWidth: borderWidth,
        );
      case AccountRole.fitter:
        return FitterIllustration(
          width: 100,
          height: 76,
          borderRadius: BorderRadius.circular(10),
          borderColor: borderColor,
          borderWidth: borderWidth,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected
          ? AppColors.badgeBg.withValues(alpha: 0.45)
          : Colors.white,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 194),
          padding: const EdgeInsets.all(19),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color:
                  isSelected ? AppColors.brandDarkGreen : AppColors.cardBorder,
              width: isSelected ? 2.0 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  SizedBox(
                    width: 100,
                    height: 76,
                    child: _buildIllustration(),
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isSelected
                          ? AppColors.brandDarkGreen
                          : Colors.white,
                      border: Border.all(
                        color: isSelected
                            ? AppColors.brandDarkGreen
                            : AppColors.radioBorder,
                        width: isSelected ? 2.0 : 1.5,
                      ),
                    ),
                    child: isSelected
                        ? const Icon(
                            Icons.check_rounded,
                            size: 15,
                            color: Colors.white,
                          )
                        : null,
                  ),
                ],
              ),
              if (badgeText != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.badgeBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    badgeText!,
                    style: AppTypography.badgeText,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Text(
                title,
                style: AppTypography.cardTitle,
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: AppTypography.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
