import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/onboarding_option.dart';

class LandingOptionCard extends StatefulWidget {
  final OnboardingOption option;
  final bool isSelected;
  final VoidCallback onTap;

  const LandingOptionCard({
    super.key,
    required this.option,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<LandingOptionCard> createState() => _LandingOptionCardState();
}

class _LandingOptionCardState extends State<LandingOptionCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final bool isSelected = widget.isSelected;
    final OnboardingOption option = widget.option;

    // Background color
    final Color bgColor =
        isSelected ? const Color(0xFF184938) : Colors.white;

    // Border color on selection & hover
    final Color borderColor = isSelected
        ? const Color(0xFF86CE90)
        : (_isHovered ? const Color(0xFF86CE90) : const Color(0xFFE4ECE5));

    final Color tagColor = isSelected
        ? const Color(0xFF86CE90)
        : const Color(0xFF75877C);

    final Color titleColor =
        isSelected ? Colors.white : const Color(0xFF152C22);

    final Color descColor = isSelected
        ? const Color(0xFFD3E4D7)
        : const Color(0xFF5E7065);

    final Color actionColor = isSelected
        ? const Color(0xFF86CE90)
        : const Color(0xFF152C22);

    final Color iconBgColor = isSelected
        ? const Color(0x3386CE90)
        : const Color(0xFFEEF5EF);

    final Color iconColor = isSelected
        ? const Color(0xFF86CE90)
        : const Color(0xFF152C22);

    final Color arcColor = isSelected
        ? const Color(0xFF103628)
        : const Color(0xFFEEF5EF);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _isHovered ? 1.02 : 1.0,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeInOut,
            constraints: const BoxConstraints(minHeight: 335.0),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(24.0),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: const Color(0xFF86CE90).withValues(alpha: 0.35),
                        blurRadius: _isHovered ? 20 : 16,
                        spreadRadius: _isHovered ? 2 : 1,
                        offset: const Offset(0, 6),
                      ),
                    ]
                  : [
                      BoxShadow(
                        color: _isHovered
                            ? const Color(0xFF86CE90).withValues(alpha: 0.15)
                            : Colors.black.withValues(alpha: 0.02),
                        blurRadius: _isHovered ? 16 : 8,
                        spreadRadius: _isHovered ? 1 : 0,
                        offset: Offset(0, _isHovered ? 6 : 2),
                      ),
                    ],
            ),
            child: Stack(
              children: [
                // 1. Decorative Quarter-Circle in top right corner (Expands on hover)
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOutCubic,
                  top: _isHovered ? -35 : -30,
                  right: _isHovered ? -35 : -30,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOutCubic,
                    width: _isHovered ? 140 : 120,
                    height: _isHovered ? 140 : 120,
                    decoration: BoxDecoration(
                      color: arcColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                // 2. Radio selection indicator at top right with Hover Animation
                Positioned(
                  top: 20,
                  right: 20,
                  child: AnimatedScale(
                    scale: _isHovered ? 1.15 : 1.0,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isSelected
                            ? const Color(0xFF86CE90)
                            : (_isHovered
                                ? const Color(0xFFEAF5EC)
                                : Colors.white),
                        border: Border.all(
                          color: isSelected
                              ? const Color(0xFF86CE90)
                              : (_isHovered
                                  ? const Color(0xFF86CE90)
                                  : const Color(0xFFD4E0D6)),
                          width: 2.0,
                        ),
                        boxShadow: _isHovered
                            ? [
                                BoxShadow(
                                  color: const Color(0xFF86CE90)
                                      .withValues(alpha: 0.35),
                                  blurRadius: 6,
                                  spreadRadius: 1,
                                ),
                              ]
                            : [],
                      ),
                      child: isSelected
                          ? Center(
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Color(0xFF184938),
                                ),
                              ),
                            )
                          : null,
                    ),
                  ),
                ),
                // 3. Card Main Contents
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20.0,
                    vertical: 22.0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Top Section: Icon Box
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: iconBgColor,
                          borderRadius: BorderRadius.circular(14.0),
                        ),
                        padding: option.id == 'build_bike'
                            ? const EdgeInsets.all(10.0)
                            : EdgeInsets.zero,
                        child: option.id == 'build_bike'
                            ? SvgPicture.asset(
                                'assets/svg/ridewise_logo_mark.svg',
                                colorFilter: ColorFilter.mode(
                                  iconColor,
                                  BlendMode.srcIn,
                                ),
                                fit: BoxFit.contain,
                              )
                            : Icon(
                                option.icon,
                                color: iconColor,
                                size: 24,
                              ),
                      ),
                      const SizedBox(height: 16.0),
                      // Middle Section: Tag, Title, Description
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${option.stepNumber} / ${option.category}',
                            style: GoogleFonts.manrope(
                              fontSize: 11.0,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.0,
                              color: tagColor,
                            ),
                          ),
                          const SizedBox(height: 8.0),
                          Text(
                            option.title,
                            style: GoogleFonts.manrope(
                              fontSize: 20.0,
                              fontWeight: FontWeight.w800,
                              color: titleColor,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 10.0),
                          Text(
                            option.description,
                            style: GoogleFonts.inter(
                              fontSize: 13.0,
                              color: descColor,
                              height: 1.45,
                            ),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16.0),
                      // Bottom Section: Action Link
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              option.actionLabel,
                              style: GoogleFonts.manrope(
                                fontSize: 13.0,
                                fontWeight: FontWeight.w700,
                                color: actionColor,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            curve: Curves.easeOutCubic,
                            margin: EdgeInsets.only(
                              left: _isHovered ? 6.0 : 4.0,
                            ),
                            child: Text(
                              '→',
                              style: GoogleFonts.inter(
                                fontSize: 13.0,
                                fontWeight: FontWeight.w700,
                                color: actionColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                // 4. Overlay Border: renders on top of top-right quarter-circle
                Positioned.fill(
                  child: IgnorePointer(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24.0),
                        border: Border.all(
                          color: borderColor,
                          width: isSelected ? 2.0 : (_isHovered ? 2.0 : 1.0),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
