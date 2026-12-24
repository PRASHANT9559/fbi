/// Generic module hub used by the eight category screens (AI, Communications,
/// Financial, Digital, Team, Field Ops, Reports, Security).
library;

import 'package:flutter/material.dart';

import 'package:fbi_intel/theme/fbi_theme.dart';

class HubItem {
  const HubItem({
    required this.title,
    required this.description,
    required this.icon,
    this.onTap,
  });

  final String title;
  final String description;
  final IconData icon;
  final VoidCallback? onTap;
}

class HubScreen extends StatelessWidget {
  const HubScreen({
    super.key,
    required this.title,
    this.subtitle = 'Tactical modules · staging',
    required this.items,
    this.onBack,
  });

  final String title;
  final String subtitle;
  final List<HubItem> items;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(title: title, subtitle: subtitle, onBack: onBack),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: const [
                  TacticalBadge(text: 'STAGING / CLASSIFIED', color: FbiColors.accentCyan),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                itemCount: items.length,
                separatorBuilder: (context, index) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final item = items[index];
                  return TacticalCard(
                    onClick: item.onTap ??
                        () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('This module is not connected in this build.'),
                            ),
                          );
                        },
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: FbiColors.surfaceElevated,
                            borderRadius: FbiShapes.small,
                            border: Border.all(color: FbiColors.surfaceHighlight),
                          ),
                          child: Icon(item.icon, size: 20, color: FbiColors.accentCyan),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item.title, style: FbiText.titleMedium),
                              const SizedBox(height: 2),
                              Text(
                                item.description,
                                style: FbiText.bodySmall.copyWith(color: FbiColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right, color: FbiColors.textMuted, size: 20),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
