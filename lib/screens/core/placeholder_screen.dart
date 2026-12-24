/// Port of the Kotlin `PlaceholderScreen` for the 22 staged modules that had
/// no dedicated implementation in the original client.
library;

import 'package:flutter/material.dart';

import 'package:fbi_intel/theme/fbi_theme.dart';

class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({
    super.key,
    required this.title,
    this.onBack,
  });

  final String title;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: title,
              subtitle: 'Module in Tactical Staging',
              onBack: onBack,
            ),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: TacticalCard(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const TacticalBadge(text: 'STAGING / CLASSIFIED', color: FbiColors.accentCyan),
                        const SizedBox(height: 12),
                        Text('$title Module', style: FbiText.titleLarge),
                        const SizedBox(height: 4),
                        Text(
                          'Tactical offline intelligence engine connecting to the shard database.',
                          textAlign: TextAlign.center,
                          style: FbiText.bodyMedium.copyWith(color: FbiColors.textSecondary),
                        ),
                      ],
                    ),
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
