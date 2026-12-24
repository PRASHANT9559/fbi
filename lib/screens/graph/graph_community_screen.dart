/// DEMO screen: Louvain community clustering.
/// Ported 1:1 from `GraphCommunityScreen.kt`. All clusters below are demo data.
library;

import 'package:flutter/material.dart';

import 'package:fbi_intel/theme/fbi_theme.dart';

class _Community {
  const _Community({
    required this.name,
    required this.nodes,
    required this.color,
    required this.risk,
    this.isCritical = false,
  });

  final String name;
  final int nodes;
  final Color color;
  final String risk;
  final bool isCritical;
}

const List<_Community> _demoCommunities = <_Community>[
  _Community(
    name: 'Delhi South Family Network',
    nodes: 23,
    color: FbiColors.infoBlue,
    risk: 'LOW RISK',
  ),
  _Community(
    name: 'Lucknow Business Logistics Circle',
    nodes: 15,
    color: FbiColors.successGreen,
    risk: 'LOW RISK',
  ),
  _Community(
    name: 'Cross-State SIM Distribution Ring',
    nodes: 8,
    color: FbiColors.alertCrimson,
    risk: 'CRITICAL THREAT',
    isCritical: true,
  ),
  _Community(
    name: 'Isolated Hawala Cell',
    nodes: 4,
    color: FbiColors.accentAmber,
    risk: 'ELEVATED RISK',
  ),
];

void _showModuleNotConnected(BuildContext context) {
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
    const SnackBar(
      content: Text('This module is not connected in this build.'),
      duration: Duration(seconds: 2),
    ),
  );
}

class GraphCommunityScreen extends StatelessWidget {
  const GraphCommunityScreen({super.key, this.onBack, this.onCommunityClick});

  final VoidCallback? onBack;
  final VoidCallback? onCommunityClick;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            TacticalHeader(
              title: 'COMMUNITY CLUSTERING (LOUVAIN)',
              subtitle:
                  'Automated Graph Partitioning & Bridge Node Identification',
              onBack: onBack,
              actions: <Widget>[
                TacticalBadge(
                  text: '${_demoCommunities.length} CLUSTERS DETECTED',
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
                itemCount: _demoCommunities.length + 2,
                separatorBuilder: (BuildContext context, int index) =>
                    const SizedBox(height: 14),
                itemBuilder: (BuildContext context, int index) {
                  if (index == 0) {
                    return TacticalButton(
                      text: 'Execute Louvain Modularity Partitioning',
                      icon: Icons.auto_awesome,
                      isPrimary: true,
                      expand: true,
                      onClick: () => _showModuleNotConnected(context),
                    );
                  }
                  if (index == 1) {
                    return TacticalCard(
                      borderColor: FbiColors.accentCyan,
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: <Widget>[
                          const Icon(
                            Icons.hub,
                            size: 24,
                            color: FbiColors.accentCyan,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  '3 CRITICAL BRIDGE NODES HIGHLIGHTED',
                                  style: FbiText.titleMedium.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Rajesh Kumar acts as cut-vertex connecting Family Network with SIM Distribution Ring.',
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
                  final _Community community = _demoCommunities[index - 2];
                  return TacticalCard(
                    onClick: () {
                      if (onCommunityClick != null) {
                        onCommunityClick!.call();
                      } else {
                        _showModuleNotConnected(context);
                      }
                    },
                    borderColor: community.color.withValues(alpha: 0.5),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Flexible(
                          child: Row(
                            children: <Widget>[
                              Icon(
                                Icons.group,
                                size: 22,
                                color: community.color,
                              ),
                              const SizedBox(width: 12),
                              Flexible(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      community.name,
                                      style: FbiText.titleMedium.copyWith(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      '${community.nodes} entities connected',
                                      style: FbiText.bodySmall.copyWith(
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        TacticalBadge(
                          text: community.risk,
                          color: community.color,
                        ),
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
