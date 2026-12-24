/// Port of the Kotlin/Compose `IntelligenceDashboardScreen`.
///
/// DEMO SCREEN: all metrics, shard splits and anomalies below are local,
/// illustrative data — not real intelligence and not backed by a live source.
library;

import 'package:flutter/material.dart';
import 'package:fbi_intel/theme/fbi_theme.dart';

class _Shard {
  const _Shard({
    required this.name,
    required this.progress,
    required this.detail,
    required this.color,
  });

  final String name;
  final double progress;
  final String detail;
  final Color color;
}

const List<_Shard> _shards = <_Shard>[
  _Shard(
    name: 'Uttar Pradesh (UP East/West)',
    progress: 0.34,
    detail: '34% · 605M records',
    color: FbiColors.accentCyan,
  ),
  _Shard(
    name: 'Maharashtra & Mumbai',
    progress: 0.18,
    detail: '18% · 320M records',
    color: FbiColors.infoBlue,
  ),
  _Shard(
    name: 'Delhi NCR Unified Circle',
    progress: 0.14,
    detail: '14% · 249M records',
    color: FbiColors.accentAmber,
  ),
  _Shard(
    name: 'Bihar & Jharkhand',
    progress: 0.12,
    detail: '12% · 213M records',
    color: FbiColors.successGreen,
  ),
];

class _Threat {
  const _Threat({
    required this.title,
    required this.count,
    required this.badge,
    required this.color,
  });

  final String title;
  final String count;
  final String badge;
  final Color color;
}

const List<_Threat> _threats = <_Threat>[
  _Threat(
    title: 'Number Hoarders',
    count: '5 Targets (>20 SIMs on single ID)',
    badge: 'HIGH',
    color: FbiColors.alertCrimson,
  ),
  _Threat(
    title: 'Address Impossibles',
    count: '12 Locations (>800km concurrent towers)',
    badge: 'MEDIUM',
    color: FbiColors.accentAmber,
  ),
  _Threat(
    title: 'Identity Rotations',
    count: '3 Subscribers (Altered KYC Name)',
    badge: 'HIGH',
    color: FbiColors.alertCrimson,
  ),
];

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return TacticalCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: FbiText.labelSmall.copyWith(
                    fontWeight: FontWeight.normal,
                    color: FbiColors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              Icon(icon, size: 16, color: color),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: FbiText.titleMedium.copyWith(
              fontFamily: 'monospace',
              fontWeight: FontWeight.bold,
              color: FbiColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _ShardBar extends StatelessWidget {
  const _ShardBar({
    required this.name,
    required this.progress,
    required this.detail,
    required this.color,
  });

  final String name;
  final double progress;
  final String detail;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text(
                name,
                style: FbiText.bodyMedium.copyWith(color: FbiColors.textPrimary),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              detail,
              style: FbiText.bodySmall.copyWith(
                fontFamily: 'monospace',
                color: FbiColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        SizedBox(
          width: double.infinity,
          height: 5,
          child: LinearProgressIndicator(
            value: progress,
            backgroundColor: FbiColors.surfaceHighlight,
            valueColor: AlwaysStoppedAnimation<Color>(color),
            minHeight: 5,
          ),
        ),
      ],
    );
  }
}

class _ThreatRow extends StatelessWidget {
  const _ThreatRow({required this.threat});

  final _Threat threat;

  @override
  Widget build(BuildContext context) {
    return TacticalCard(
      shape: FbiShapes.small,
      backgroundColor: FbiColors.surfaceElevated,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  threat.title,
                  style: FbiText.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                    color: FbiColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  threat.count,
                  style: FbiText.bodySmall.copyWith(
                    color: FbiColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TacticalBadge(text: threat.badge, color: threat.color),
        ],
      ),
    );
  }
}

class IntelligenceDashboardScreen extends StatelessWidget {
  const IntelligenceDashboardScreen({super.key, this.onBack});

  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[
      const TacticalCollisionAlert(
        title: '3 ACTIVE WATCHLIST HITS',
        message:
            'High-priority tripwire triggered across telecom circle migrations in the last 60 minutes.',
        badgeText: 'CRITICAL ALERT',
        isCrimson: true,
      ),
      Row(
        children: [
          const Expanded(
            child: _StatCard(
              title: 'INDEXED RECORDS',
              value: '1,780,452,190',
              icon: Icons.analytics,
              color: FbiColors.accentCyan,
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: _StatCard(
              title: 'QUERIES TODAY',
              value: '247 EXECUTED',
              icon: Icons.search,
              color: FbiColors.infoBlue,
            ),
          ),
        ],
      ),
      Row(
        children: [
          const Expanded(
            child: _StatCard(
              title: 'ACTIVE CASES',
              value: '12 OPERATIONAL',
              icon: Icons.assignment,
              color: FbiColors.accentAmber,
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: _StatCard(
              title: 'WATCHLIST HITS',
              value: '3 CONFIRMED',
              icon: Icons.warning_amber_rounded,
              color: FbiColors.alertCrimson,
            ),
          ),
        ],
      ),
      TacticalCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'SHARD DISTRIBUTION BY JURISDICTION',
              style: FbiText.titleMedium.copyWith(
                fontWeight: FontWeight.bold,
                color: FbiColors.textPrimary,
              ),
            ),
            for (final shard in _shards) ...[
              const SizedBox(height: 12),
              _ShardBar(
                name: shard.name,
                progress: shard.progress,
                detail: shard.detail,
                color: shard.color,
              ),
            ],
          ],
        ),
      ),
      TacticalCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'LIVE SYNDICATE ANOMALIES',
              style: FbiText.titleMedium.copyWith(
                fontWeight: FontWeight.bold,
                color: FbiColors.textPrimary,
              ),
            ),
            for (final threat in _threats) ...[
              const SizedBox(height: 10),
              _ThreatRow(threat: threat),
            ],
          ],
        ),
      ),
    ];

    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'INTELLIGENCE HUD',
              subtitle: 'Shard Real-Time Status · DEMO DATA',
              onBack: onBack,
              actions: const [
                TacticalBadge(
                  text: 'DEMO DATA',
                  color: FbiColors.accentAmber,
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
