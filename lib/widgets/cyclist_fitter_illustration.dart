import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

class CyclistFitterIllustration extends StatelessWidget {
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;
  final Color borderColor;
  final double borderWidth;

  const CyclistFitterIllustration({
    super.key,
    this.width,
    this.height,
    this.borderRadius,
    this.borderColor = AppColors.cardBorder,
    this.borderWidth = 1.5,
  });

  @override
  Widget build(BuildContext context) {
    final content = AspectRatio(
      aspectRatio: 3 / 2,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final effectiveRadius =
              borderRadius ?? BorderRadius.circular(w * 0.08);

          return Container(
            foregroundDecoration: BoxDecoration(
              borderRadius: effectiveRadius,
              border: Border.all(
                color: borderColor,
                width: borderWidth,
              ),
            ),
            child: ClipRRect(
              borderRadius: effectiveRadius,
              child: Image.asset(
                'assets/images/updated/cyclist_fitter.png',
                fit: BoxFit.cover,
                width: constraints.maxWidth,
                height: constraints.maxHeight,
              ),
            ),
          );
        },
      ),
    );

    if (width != null || height != null) {
      return SizedBox(
        width: width,
        height: height,
        child: content,
      );
    }

    return content;
  }
}
