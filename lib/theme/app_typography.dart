import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

class AppTypography {
  // Headings — Manrope
  static TextStyle welcomeHeadline = GoogleFonts.manrope(
    fontSize: 34.0,
    fontWeight: FontWeight.w700,
    height: 41.0 / 34.0,
    letterSpacing: -0.7,
    color: AppColors.brandDarkGreen,
  );

  static TextStyle screenHeadline = GoogleFonts.manrope(
    fontSize: 28.0,
    fontWeight: FontWeight.w700,
    height: 34.0 / 28.0,
    letterSpacing: -0.7,
    color: AppColors.brandDarkGreen,
  );

  static TextStyle wordmark = GoogleFonts.manrope(
    fontSize: 23.0,
    fontWeight: FontWeight.w700,
    height: 28.0 / 23.0,
    letterSpacing: -0.7,
    color: AppColors.brandDarkGreen,
  );

  // Body & UI — Inter
  static TextStyle bodyLarge = GoogleFonts.inter(
    fontSize: 16.0,
    fontWeight: FontWeight.w400,
    height: 22.0 / 16.0,
    color: AppColors.textMuted,
  );

  static TextStyle bodyMedium = GoogleFonts.inter(
    fontSize: 14.0,
    fontWeight: FontWeight.w400,
    height: 20.0 / 14.0,
    color: AppColors.textMuted,
  );

  static TextStyle bodySmall = GoogleFonts.inter(
    fontSize: 13.0,
    fontWeight: FontWeight.w400,
    height: 19.0 / 13.0,
    color: AppColors.textMuted,
  );

  static TextStyle inputLabel = GoogleFonts.inter(
    fontSize: 13.0,
    fontWeight: FontWeight.w500,
    height: 18.0 / 13.0,
    color: AppColors.textDark,
  );

  static TextStyle inputText = GoogleFonts.inter(
    fontSize: 14.0,
    fontWeight: FontWeight.w400,
    height: 20.0 / 14.0,
    color: AppColors.textDark,
  );

  static TextStyle inputHint = GoogleFonts.inter(
    fontSize: 14.0,
    fontWeight: FontWeight.w400,
    height: 20.0 / 14.0,
    color: AppColors.textMuted.withValues(alpha: 0.7),
  );

  static TextStyle errorText = GoogleFonts.inter(
    fontSize: 12.0,
    fontWeight: FontWeight.w500,
    height: 16.0 / 12.0,
    color: AppColors.errorRed,
  );

  static TextStyle buttonText = GoogleFonts.inter(
    fontSize: 15.0,
    fontWeight: FontWeight.w600,
    height: 22.0 / 15.0,
    color: Colors.white,
  );

  static TextStyle buttonTextDisabled = GoogleFonts.inter(
    fontSize: 15.0,
    fontWeight: FontWeight.w600,
    height: 22.0 / 15.0,
    color: AppColors.textDisabled,
  );

  static TextStyle badgeText = GoogleFonts.inter(
    fontSize: 9.0,
    fontWeight: FontWeight.w700,
    height: 13.0 / 9.0,
    letterSpacing: 0.4,
    color: AppColors.brandDarkGreen,
  );

  static TextStyle navTitle = GoogleFonts.inter(
    fontSize: 14.0,
    fontWeight: FontWeight.w600,
    height: 20.0 / 14.0,
    color: AppColors.brandDarkGreen,
  );

  static TextStyle stepTag = GoogleFonts.inter(
    fontSize: 10.0,
    fontWeight: FontWeight.w700,
    height: 14.0 / 10.0,
    letterSpacing: 0.5,
    color: AppColors.textMuted,
  );

  static TextStyle stepTracker = GoogleFonts.inter(
    fontSize: 10.0,
    fontWeight: FontWeight.w600,
    height: 14.0 / 10.0,
    letterSpacing: 0.4,
    color: AppColors.brandDarkGreen,
  );

  static TextStyle cardTitle = GoogleFonts.inter(
    fontSize: 20.0,
    fontWeight: FontWeight.w600,
    height: 29.0 / 20.0,
    color: AppColors.brandDarkGreen,
  );

  static TextStyle linkText = GoogleFonts.inter(
    fontSize: 13.0,
    fontWeight: FontWeight.w600,
    height: 18.0 / 13.0,
    color: AppColors.brandDarkGreen,
  );

  static TextStyle helperText = GoogleFonts.inter(
    fontSize: 12.0,
    fontWeight: FontWeight.w400,
    height: 17.0 / 12.0,
    color: AppColors.textMuted,
  );
}
