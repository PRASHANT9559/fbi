/// Port of the Kotlin/Compose `ComparativeAnalysisScreen`.
///
/// DEMO SCREEN: the two target profiles and shared vectors below are local,
/// illustrative data — not real intelligence and not backed by a live source.
library;

import 'package:flutter/material.dart';
import 'package:fbi_intel/theme/fbi_theme.dart';

class _SuspectProfile {
  const _SuspectProfile({
    required this.title,
    required this.name,
    required this.details,
    required this.badgeColor,
  });

  final String title;
  final String name;
  final List<String> details;
  final Color badgeColor;
}

const List<_SuspectProfile> _suspects = <_SuspectProfile>[
  _SuspectProfile(
    title: 'TARGET ALPHA',
    name: 'Rajesh Kumar',
    details: <String>[
      'Age: ~30',
      'Route: Delhi → Lucknow',
      'Carrier: Jio (UP East)',
      'Active SIMs: 3',
      'Father: Ram Kumar',
    ],
    badgeColor: FbiColors.alertCrimson,
  ),
  _SuspectProfile(
    title: 'TARGET BRAVO',
    name: 'Suresh Sharma',
    details: <String>[
      'Age: ~35',
      'Route: Delhi → Lucknow',
      'Carrier: Jio (UP East)',
      'Active SIMs: 5',
      'Father: Hari Sharma',
    ],
    badgeColor: FbiColors.infoBlue,
  ),
];

class _SharedVector {
  const _SharedVector({
    required this.label,
    required this.value,
    this.isMonospace = false,
  });

  final String label;
  final String value;
  final bool isMonospace;
}

const List<_SharedVector> _sharedVectors = <_SharedVector>[
  _SharedVector(
    label: 'Identical Pincode Zone',
    value: '226001 (Hazratganj, Lucknow)',
  ),
  _SharedVector(
    label: 'Shared Alternate Number',
    value: '9111111111 (Registered on both dossiers)',
    isMonospace: true,
  ),
  _SharedVector(
    label: 'Carrier & Circle Cluster',
    value: 'Jio Telecom · UP East Circle (Simultaneous)',
  ),
  _SharedVector(
    label: 'Synchronous Migration',
    value: 'Both relocated from Delhi NCR in Q3 2020',
  ),
];

class _SuspectProfileCard extends StatelessWidget {
  const _SuspectProfileCard({required this.profile});

  final _SuspectProfile profile;

  @override
  Widget build(BuildContext context) {
    return TacticalCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TacticalBadge(text: profile.title, color: profile.badgeColor),
          const SizedBox(height: 6),
          Text(
            profile.name,
            style: FbiText.titleMedium.copyWith(
              fontWeight: FontWeight.bold,
              color: FbiColors.textPrimary,
            ),
          ),
          for (final detail in profile.details) ...[
            const SizedBox(height: 6),
            Text(
              detail,
              style: FbiText.bodySmall.copyWith(
                color: FbiColors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CommonVectorItem extends StatelessWidget {
  const _CommonVectorItem({required this.vector});

  final _SharedVector vector;

  @override
  Widget build(BuildContext context) {
    return TacticalCard(
      shape: FbiShapes.small,
      backgroundColor: FbiColors.surfaceElevated,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Icon(
            Icons.check_circle,
            size: 16,
            color: FbiColors.successGreen,
            semanticLabel: 'Match',
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  vector.label,
                  style: FbiText.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                    color: FbiColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  vector.value,
                  style: FbiText.bodySmall.copyWith(
                    fontFamily: vector.isMonospace ? 'monospace' : null,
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
}

class ComparativeAnalysisScreen extends StatelessWidget {
  const ComparativeAnalysisScreen({super.key, this.onBack});

  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[
      const TacticalCollisionAlert(
        title: 'STRONG KINSHIP & CARRIER MATCH',
        message:
            'Suspect A and Suspect B share common pincode, alternate contact number, and migration trail.',
        badgeText: 'HIGH AFFINITY',
        isCrimson: false,
      ),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: _SuspectProfileCard(profile: _suspects[0])),
          const SizedBox(width: 12),
          Expanded(child: _SuspectProfileCard(profile: _suspects[1])),
        ],
      ),
      TacticalCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'VERIFIED SHARED VECTORS',
              style: FbiText.titleMedium.copyWith(
                fontWeight: FontWeight.bold,
                color: FbiColors.textPrimary,
              ),
            ),
            for (final vector in _sharedVectors) ...[
              const SizedBox(height: 10),
              _CommonVectorItem(vector: vector),
            ],
          ],
        ),
      ),
      TacticalButton(
        text: 'Visualize Overlaid Graph In Canvas',
        icon: Icons.hub,
        isPrimary: true,
        expand: true,
        onClick: onBack ??
            () {
              ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                const SnackBar(
                  content: Text('This module is not connected in this build.'),
                ),
              );
            },
      ),
    ];

    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'CROSS-TARGET COMPARISON',
              subtitle: 'Side-by-Side Metadata & Commonality Linker',
              onBack: onBack,
              actions: const [
                TacticalBadge(
                  text: '87% CORRELATION',
                  color: FbiColors.accentCyan,
                ),
              ],
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(
                  horizontal: FbiSpacing.spaceMd,
                  vertical: 8,
                ),
                itemCount: items.length,
                separatorBuilder: (context, index) => const SizedBox(height: 14),
                itemBuilder: (context, index) => items[index],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
