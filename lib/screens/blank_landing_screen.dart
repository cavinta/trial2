import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Temporary blank landing page destination after tapping Sign In.
class BlankLandingScreen extends StatelessWidget {
  const BlankLandingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppColors.screenBg,
      body: SafeArea(
        child: SizedBox.expand(),
      ),
    );
  }
}
