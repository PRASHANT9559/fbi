/// Port of the Kotlin/Compose `P2pSyncScreen`.
///
/// DEMO SCREEN: the mesh topology and datasets below are illustrative demo
/// data, not a live peer-to-peer connection or real intelligence.
library;

import 'package:flutter/material.dart';

import 'package:fbi_intel/theme/fbi_theme.dart';

class _SyncItem {
  const _SyncItem({
    required this.title,
    required this.detail,
    required this.icon,
  });

  final String title;
  final String detail;
  final IconData icon;
}

const List<_SyncItem> _syncItems = <_SyncItem>[
  _SyncItem(
    title: 'Shared Case Whiteboard',
    detail: 'Delta-state node and link synchronization',
    icon: Icons.check_circle,
  ),
  _SyncItem(
    title: 'Collaborative Watchlist',
    detail: 'Tripwire updates broadcast instantly to all field units',
    icon: Icons.check_circle,
  ),
  _SyncItem(
    title: 'Encrypted Transport',
    detail: 'Noise Protocol Framework + ChaCha20-Poly1305 authenticated',
    icon: Icons.lock,
  ),
  _SyncItem(
    title: 'Audit Log Aggregation',
    detail: 'Multi-party immutable operational timeline',
    icon: Icons.check_circle,
  ),
];

class P2pSyncScreen extends StatelessWidget {
  const P2pSyncScreen({super.key, this.onBack});

  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'OFFLINE P2P CRDT SYNC',
              subtitle: 'Wi-Fi Direct Conflict-Free Replicated Data Mesh',
              onBack: onBack,
              actions: const [
                TacticalBadge(
                  text: '3 AGENTS MESHED',
                  color: FbiColors.successGreen,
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
                  _MeshTopologyCard(),
                  SizedBox(height: 14),
                  _SyncDatasetsCard(),
                  SizedBox(height: 14),
                  _SyncPulseButton(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MeshTopologyCard extends StatelessWidget {
  const _MeshTopologyCard();

  @override
  Widget build(BuildContext context) {
    return TacticalCard(
      borderColor: FbiColors.accentCyan,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'FIELD MESH TOPOLOGY',
                  style: FbiText.titleMedium.copyWith(
                    fontWeight: FontWeight.bold,
                    color: FbiColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const TacticalBadge(
                text: 'AIR-GAPPED',
                color: FbiColors.accentCyan,
              ),
            ],
          ),
          const SizedBox(height: 10),
          const _TopologyTree(),
          const SizedBox(height: 10),
          Text(
            'Zero internet dependency. P2P consensus uses Lamport Timestamps & CRDTs.',
            style: FbiText.bodySmall.copyWith(color: FbiColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _TopologyTree extends StatelessWidget {
  const _TopologyTree();

  @override
  Widget build(BuildContext context) {
    return TacticalCard(
      backgroundColor: FbiColors.surfaceElevated,
      shape: FbiShapes.small,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Host: Unit-Alpha (Coordinator)',
            style: FbiText.bodySmall.copyWith(
              fontFamily: 'monospace',
              color: FbiColors.accentCyan,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '├── Peer 1: Unit-Bravo (Field Operative)',
            style: FbiText.bodySmall.copyWith(
              fontFamily: 'monospace',
              color: FbiColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '└── Peer 2: Unit-Charlie (Surveillance)',
            style: FbiText.bodySmall.copyWith(
              fontFamily: 'monospace',
              color: FbiColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _SyncDatasetsCard extends StatelessWidget {
  const _SyncDatasetsCard();

  @override
  Widget build(BuildContext context) {
    return TacticalCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'SYNCHRONIZED DATASETS',
            style: FbiText.labelSmall.copyWith(color: FbiColors.textSecondary),
          ),
          for (final item in _syncItems) ...[
            const SizedBox(height: 10),
            _SyncRow(item: item),
          ],
        ],
      ),
    );
  }
}

class _SyncRow extends StatelessWidget {
  const _SyncRow({required this.item});

  final _SyncItem item;

  @override
  Widget build(BuildContext context) {
    return TacticalCard(
      backgroundColor: FbiColors.surfaceElevated,
      shape: FbiShapes.small,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(item.icon, size: 16, color: FbiColors.successGreen),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: FbiText.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                    color: FbiColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  item.detail,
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

class _SyncPulseButton extends StatelessWidget {
  const _SyncPulseButton();

  @override
  Widget build(BuildContext context) {
    // No sync module is connected in this demo build, so this stays a no-op.
    return const TacticalButton(
      text: 'Broadcast Manual Sync Pulse',
      icon: Icons.sync,
      onClick: _noOp,
      isPrimary: true,
      expand: true,
    );
  }
}

void _noOp() {}
