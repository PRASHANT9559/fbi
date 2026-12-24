/// Port of the Kotlin `SelfDestructScreen`.
///
/// DEMO / STAGING SCREEN: no self-destruct timer, dead-man's switch or
/// crypto-shred routine is implemented in this build. The native
/// `fbi_self_destruct_timer` / `fbi_dead_mans_switch` exports return 0
/// (unavailable), so this screen states that instead of claiming "ARMED".
library;

import 'package:flutter/material.dart';

import 'package:fbi_intel/theme/fbi_theme.dart';

class SelfDestructScreen extends StatelessWidget {
  const SelfDestructScreen({super.key, this.onBack});

  final VoidCallback? onBack;

  Widget _step(String label, String description) {
    return TacticalCard(
      backgroundColor: FbiColors.surfaceElevated,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: FbiColors.textSecondary,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: FbiText.labelSmall.copyWith(
                    color: FbiColors.textSecondary,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'monospace',
                  ),
                ),
                Text(
                  description,
                  style: FbiText.bodySmall.copyWith(
                    color: FbiColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'SELF-DESTRUCT & CRYPTO-WIPE',
              subtitle: 'Staging Screen — No Wipe Timer Is Implemented',
              onBack: onBack,
              actions: const [
                TacticalBadge(
                  text: 'NOT IMPLEMENTED',
                  color: FbiColors.accentAmber,
                ),
              ],
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                children: [
                  const TacticalCollisionAlert(
                    title: 'SELF-DESTRUCT NOT IMPLEMENTED',
                    message:
                        'No dead-man\'s switch, timer or crypto-shred routine is '
                        'connected in this build. No data will be wiped automatically.',
                    badgeText: 'UNAVAILABLE',
                    isCrimson: true,
                  ),
                  const SizedBox(height: 14),
                  TacticalCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'WIPE TIMER STATUS',
                          style: FbiText.titleMedium.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _step(
                          'Self-destruct timer',
                          'Native export fbi_self_destruct_timer returns 0 '
                              '(unavailable). No schedule is persisted.',
                        ),
                        const SizedBox(height: 10),
                        _step(
                          'Dead-man\'s switch',
                          'Native export fbi_dead_mans_switch returns 0 '
                              '(unavailable). No heartbeat is monitored.',
                        ),
                        const SizedBox(height: 10),
                        _step(
                          'Crypto-shred / zeroization',
                          'No keystore purge or wipe routine is executed by '
                              'this build.',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  TacticalCard(
                    borderColor:
                        FbiColors.alertCrimson.withValues(alpha: 0.5),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ZEROIZATION PROTOCOL — NOT IMPLEMENTED',
                          style: FbiText.titleMedium.copyWith(
                            color: FbiColors.alertCrimson,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'No hardware key purge, SQLite journal deletion, '
                          'flash overwrite, shard-handle unmap or sandbox reset '
                          'is performed by this screen.',
                          style: FbiText.bodySmall,
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'The app-lock PIN and encrypted local drafts are '
                          'separate features and are unaffected.',
                          style: FbiText.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  TacticalButton(
                    text: 'Keep-Alive Heartbeat — Not Implemented in This Build',
                    icon: Icons.security,
                    isPrimary: false,
                    expand: true,
                    enabled: false,
                    onClick: () {},
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
