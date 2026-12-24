/// Port of the Kotlin `SteganographyScreen`.
///
/// DEMO / STAGING SCREEN: there is no hidden stealth layer and no override
/// secret in this build. The native `fbi_steganography_unlock` export always
/// returns 0 (unavailable), so the override control is disabled and never
/// unlocks without a verified code.
library;

import 'package:flutter/material.dart';

import 'package:fbi_intel/theme/fbi_theme.dart';

class SteganographyScreen extends StatelessWidget {
  const SteganographyScreen({
    super.key,
    this.onBack,
  });

  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'UTILITY CALCULATOR (DEMO COVER)',
              subtitle: 'Staging Screen — No Stealth Layer Is Implemented',
              onBack: onBack,
              actions: const [
                TacticalBadge(
                  text: 'NOT IMPLEMENTED',
                  color: FbiColors.accentAmber,
                ),
              ],
            ),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 72,
                        height: 72,
                        decoration: const BoxDecoration(
                          color: FbiColors.surfaceElevated,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.calculate,
                          size: 36,
                          color: FbiColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      TacticalCard(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Text(
                              'STEALTH OVERRIDE UNAVAILABLE',
                              textAlign: TextAlign.center,
                              style: FbiText.titleMedium.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'No hidden layer or override secret is stored in '
                              'this build. The native steganography unlock '
                              'export reports unavailable (0), so no code can '
                              'reveal a covert layer.',
                              textAlign: TextAlign.center,
                              style: FbiText.bodySmall.copyWith(
                                color: FbiColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      TacticalButton(
                        text: 'Enter Stealth Override Code (Not Implemented)',
                        icon: Icons.lock_outline,
                        isPrimary: false,
                        expand: true,
                        enabled: false,
                        onClick: () {},
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
