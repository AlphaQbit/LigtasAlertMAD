import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../tokens.dart';
import '../typography.dart';
import 'hazard_border.dart';
import 'radar_decoration.dart';

/// Local campus photography with WEB's dark overlay and real project logo.
class CampusHeader extends StatelessWidget {
  const CampusHeader({
    super.key,
    required this.subtitle,
    this.prominent = false,
    this.accentWordmark = false,
    this.content,
    this.minHeight = 96,
  });

  final String subtitle;
  final bool prominent;
  final bool accentWordmark;
  final Widget? content;

  /// Minimum height of the brand row when [content] is null. Home passes a
  /// smaller value so the decorative header costs less of the first screen.
  final double minHeight;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(18),
    child: Stack(
      children: [
        Positioned.fill(
          child: Image.asset(
            'assets/images/school-cover-dark.jpg',
            fit: BoxFit.cover,
            cacheWidth: 768,
            excludeFromSemantics: true,
          ),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                transform: const GradientRotation(-math.pi / 12),
                colors: content == null
                    ? const [
                        Color(0x80050912),
                        Color(0xB8050912),
                        Color(0xF2050912),
                      ]
                    : const [
                        Color(0x66050912),
                        Color(0xA6050912),
                        Color(0xE6050912),
                      ],
                stops: const [0, .45, 1],
              ),
            ),
          ),
        ),
        const Positioned.fill(child: RadarDecoration()),
        SafeArea(
          bottom: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: content != null ? 0 : (prominent ? 160 : minHeight),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        width: prominent ? 64 : 44,
                        height: prominent ? 64 : 44,
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: content == null
                              ? const Color(0x1AFFFFFF)
                              : const Color(0xF2FFFFFF),
                          border: Border.all(color: const Color(0x24FFFFFF)),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Image.asset(
                          'assets/images/ligtasLOGO.png',
                          fit: BoxFit.contain,
                          cacheWidth: 160,
                          excludeFromSemantics: true,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text.rich(
                              TextSpan(
                                children: [
                                  const TextSpan(text: 'Ligtas'),
                                  TextSpan(
                                    text: 'Alert',
                                    style: TextStyle(
                                      color: accentWordmark
                                          ? const Color(0xFFFB7185)
                                          : Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                              style: LigtasTypography.displaySmall.copyWith(
                                color: Colors.white,
                                fontSize: prominent ? 28 : 22,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              subtitle,
                              style: LigtasTypography.bodySecondary.copyWith(
                                color: LigtasColors.darkTextPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (content != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                  child: content!,
                ),
            ],
          ),
        ),
        const Positioned(top: 0, left: 0, right: 0, child: HazardBorder()),
      ],
    ),
  );
}
