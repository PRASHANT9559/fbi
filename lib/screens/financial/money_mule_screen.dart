/// DEMO screen: money mule / AML pattern radar.
/// All data below is illustrative demo data, not real intelligence.
library;

import 'package:flutter/material.dart';

import 'package:fbi_intel/theme/fbi_theme.dart';

class _MuleType {
  const _MuleType({
    required this.title,
    required this.pattern,
    required this.alert,
    required this.riskLevel,
    required this.riskColor,
  });

  final String title;
  final String pattern;
  final String alert;
  final String riskLevel;
  final Color riskColor;
}

const List<_MuleType> _muleTypes = [
  _MuleType(
    title: 'Funnel Account Hub',
    pattern: '50 source UPI accounts → 1 central beneficiary → immediate cash ATM withdrawal',
    alert: 'Single account absorbed ₹18,40,000 from 50 distinct accounts within 7 calendar days.',
    riskLevel: 'CRITICAL',
    riskColor: FbiColors.alertCrimson,
  ),
  _MuleType(
    title: 'Rapid Layering Chain',
    pattern: 'Hop A → Hop B → Hop C → Hop D → Hop E (5 sequential transfers within 24 hours)',
    alert: '₹5,00,000 fragmented across 5 cooperative bank accounts with zero idle dwell time.',
    riskLevel: 'HIGH RISK',
    riskColor: FbiColors.alertCrimson,
  ),
  _MuleType(
    title: 'Structured Smurfing',
    pattern: 'Systematic bursts of micro-transactions capped just below ₹10,000 reporting threshold',
    alert: '15 back-to-back IMPS transactions between ₹9,850 and ₹9,990 to circumvent AML alerts.',
    riskLevel: 'WARNING',
    riskColor: FbiColors.accentAmber,
  ),
];

class MoneyMuleScreen extends StatelessWidget {
  const MoneyMuleScreen({super.key, this.onBack});

  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'MONEY MULE & AML RADAR',
              subtitle: 'Automated Layering, Funneling & Smurfing Detection',
              onBack: onBack,
              actions: const [
                TacticalBadge(
                  text: '3 SCHEMES FLAGGED',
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
                children: [
                  const TacticalCollisionAlert(
                    title: 'SYNDICATE AML WARNING',
                    message:
                        'High-velocity fund layering identified across 3 financial '
                        'entities linked to primary suspect cluster.',
                    badgeText: 'FINANCIAL TRIPWIRE',
                    isCrimson: true,
                  ),
                  for (final mule in _muleTypes) ...[
                    const SizedBox(height: 14),
                    _MuleCard(mule: mule),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MuleCard extends StatelessWidget {
  const _MuleCard({required this.mule});

  final _MuleType mule;

  @override
  Widget build(BuildContext context) {
    return TacticalCard(
      borderColor: mule.riskColor.withValues(alpha: 0.5),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.account_balance, size: 18, color: mule.riskColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  mule.title,
                  style: FbiText.titleMedium.copyWith(
                    fontWeight: FontWeight.bold,
                    color: FbiColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TacticalBadge(text: mule.riskLevel, color: mule.riskColor),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            mule.pattern,
            style: FbiText.bodyMedium.copyWith(
              fontFamily: 'monospace',
              fontWeight: FontWeight.w600,
              color: FbiColors.accentCyan,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            mule.alert,
            style: FbiText.bodySmall.copyWith(color: FbiColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
