/// DEMO screen: benami (proxy-held) asset detector.
/// All data below is illustrative demo data, not real intelligence.
library;

import 'package:flutter/material.dart';

import 'package:fbi_intel/theme/fbi_theme.dart';

class _BenamiAsset {
  const _BenamiAsset({
    required this.title,
    required this.detail,
    required this.icon,
  });

  final String title;
  final String detail;
  final IconData icon;
}

const List<_BenamiAsset> _assets = [
  _BenamiAsset(
    title: '3 Linked Bank Accounts',
    detail: '₹85,00,000 Cumulative Balance',
    icon: Icons.account_balance,
  ),
  _BenamiAsset(
    title: '2 High-Value Vehicles',
    detail: 'BMW 3-Series (DL4C...) & Fortuner (UP32...)',
    icon: Icons.directions_car,
  ),
  _BenamiAsset(
    title: 'GST Entity Registration',
    detail: '₹2.14 Cr Reported Annual Turnover',
    icon: Icons.receipt,
  ),
];

class BenamiNetworkScreen extends StatelessWidget {
  const BenamiNetworkScreen({super.key, this.onBack});

  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'BENAMI ASSET DETECTOR',
              subtitle: 'Income-to-Asset Mismatch & Proxy Holder Discovery',
              onBack: onBack,
              actions: const [
                TacticalBadge(
                  text: '94% PROBABILITY',
                  color: FbiColors.alertCrimson,
                ),
              ],
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: FbiSpacing.spaceMd,
                  vertical: 8,
                ),
                children: const [
                  TacticalCollisionAlert(
                    title: 'SEVERE INCOME-ASSET ASYMMETRY',
                    message:
                        "Individual registered as 'Student / Dependent' controls "
                        '₹85 Lakh in bank balances and ₹2 Cr GST turnover.',
                    badgeText: 'BENAMI FRONT DETECTED',
                    isCrimson: true,
                  ),
                  SizedBox(height: 14),
                  _SubjectCard(),
                  SizedBox(height: 14),
                  _AssetsCard(),
                  SizedBox(height: 14),
                  _BeneficialOwnerCard(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SubjectCard extends StatelessWidget {
  const _SubjectCard();

  @override
  Widget build(BuildContext context) {
    return TacticalCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Rajesh Kumar (Age 25)',
                  style: FbiText.titleMedium.copyWith(
                    fontWeight: FontWeight.bold,
                    color: FbiColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const TacticalBadge(
                text: 'NOMINAL HOLDER',
                color: FbiColors.accentAmber,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Declared Occupation: Student · Father: Daily Wage Worker',
            style: FbiText.bodySmall.copyWith(color: FbiColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _AssetsCard extends StatelessWidget {
  const _AssetsCard();

  @override
  Widget build(BuildContext context) {
    return TacticalCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'DISPROPORTIONATE REGISTERED HOLDINGS',
            style: FbiText.labelSmall.copyWith(color: FbiColors.textSecondary),
          ),
          for (final asset in _assets) ...[
            const SizedBox(height: 10),
            _AssetRow(asset: asset),
          ],
        ],
      ),
    );
  }
}

class _AssetRow extends StatelessWidget {
  const _AssetRow({required this.asset});

  final _BenamiAsset asset;

  @override
  Widget build(BuildContext context) {
    return TacticalCard(
      backgroundColor: FbiColors.surfaceElevated,
      shape: FbiShapes.small,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(asset.icon, size: 18, color: FbiColors.accentCyan),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  asset.title,
                  style: FbiText.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                    color: FbiColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  asset.detail,
                  style: FbiText.bodySmall.copyWith(
                    fontFamily: 'monospace',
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

class _BeneficialOwnerCard extends StatelessWidget {
  const _BeneficialOwnerCard();

  @override
  Widget build(BuildContext context) {
    return TacticalCard(
      borderColor: FbiColors.accentCyan,
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Icon(
            Icons.hub,
            size: 28,
            color: FbiColors.accentCyan,
            semanticsLabel: 'Owner Link',
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'PREDICTED BENEFICIAL OWNER: SURESH AGARWAL',
                  style: FbiText.titleMedium.copyWith(
                    fontWeight: FontWeight.bold,
                    color: FbiColors.accentCyan,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Co-located residential address · 2-Hop graph dependency · '
                  '8 shared contacts',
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
}
