import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../theme/app_typography.dart';

class SystemBar extends StatelessWidget {
  const SystemBar({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: Stack(
        children: [
          Positioned(
            left: 8,
            top: 15,
            child: Text(
              '9:41',
              style: AppTypography.navTitle.copyWith(
                fontSize: 14,
                color: const Color(0xFF202820),
              ),
            ),
          ),
          Positioned(
            right: 8,
            top: 19,
            child: SvgPicture.asset(
              'assets/svg/system_indicators.svg',
              width: 62,
              height: 14,
              fit: BoxFit.contain,
            ),
          ),
        ],
      ),
    );
  }
}
