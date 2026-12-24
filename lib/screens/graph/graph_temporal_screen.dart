/// DEMO screen: temporal network evolution.
/// Ported 1:1 from `GraphTemporalScreen.kt`. All epochs below are demo data.
library;

import 'package:flutter/material.dart';

import 'package:fbi_intel/theme/fbi_theme.dart';

class _TimelineNode {
  const _TimelineNode({
    required this.year,
    required this.connections,
    required this.location,
    this.alert,
  });

  final String year;
  final int connections;
  final String location;
  final String? alert;
}

const List<_TimelineNode> _demoTimeline = <_TimelineNode>[
  _TimelineNode(
    year: '2018',
    connections: 3,
    location: 'Delhi NCR (Local Family Cluster)',
  ),
  _TimelineNode(
    year: '2020',
    connections: 7,
    location: 'Delhi + UP East (Telecom Migration)',
    alert: '2.3× RAPID EXPANSION',
  ),
  _TimelineNode(
    year: '2022',
    connections: 15,
    location: 'Multi-State (Delhi, UP, Maharashtra, Bihar)',
  ),
  _TimelineNode(
    year: '2024',
    connections: 22,
    location: 'Pan-India Distributed Syndicate',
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

class GraphTemporalScreen extends StatelessWidget {
  const GraphTemporalScreen({super.key, this.onBack, this.onPlayAnimation});

  final VoidCallback? onBack;
  final VoidCallback? onPlayAnimation;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            TacticalHeader(
              title: 'TEMPORAL NETWORK EVOLUTION',
              subtitle: 'Historical Graph Topology Chronology (2018–2024)',
              onBack: onBack,
              actions: <Widget>[
                TacticalBadge(
                  text: '${_demoTimeline.length} EPOCHS RECORDED',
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
                itemCount: _demoTimeline.length + 2,
                separatorBuilder: (BuildContext context, int index) =>
                    const SizedBox(height: 14),
                itemBuilder: (BuildContext context, int index) {
                  if (index == 0) {
                    return TacticalButton(
                      text: 'Play Temporal Evolution Animation',
                      icon: Icons.play_arrow,
                      isPrimary: true,
                      expand: true,
                      onClick: () {
                        if (onPlayAnimation != null) {
                          onPlayAnimation!.call();
                        } else {
                          _showModuleNotConnected(context);
                        }
                      },
                    );
                  }
                  if (index == 1) {
                    return const TacticalCollisionAlert(
                      title: '2020 SYNDICATE INFLECTION POINT',
                      message:
                          'Network connections more than doubled in Q3 2020 corresponding with simultaneous bulk SIM acquisitions.',
                      badgeText: 'GROWTH SPIKE',
                      isCrimson: false,
                    );
                  }
                  final _TimelineNode node = _demoTimeline[index - 2];
                  return TacticalCard(
                    borderColor: node.alert != null
                        ? FbiColors.accentAmber.withValues(alpha: 0.5)
                        : FbiColors.surfaceHighlight,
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
                              const Icon(
                                Icons.schedule,
                                size: 20,
                                color: FbiColors.accentCyan,
                              ),
                              const SizedBox(width: 12),
                              Flexible(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Row(
                                      children: <Widget>[
                                        Text(
                                          node.year,
                                          style: FbiText.titleMedium.copyWith(
                                            fontFamily: 'monospace',
                                            fontWeight: FontWeight.bold,
                                            color: FbiColors.accentCyan,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          '· ${node.connections} Nodes',
                                          style: FbiText.titleMedium.copyWith(
                                            color: FbiColors.textPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      node.location,
                                      style: FbiText.bodySmall.copyWith(
                                        color: FbiColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (node.alert != null) ...<Widget>[
                          const SizedBox(width: 8),
                          TacticalBadge(
                            text: node.alert!,
                            color: FbiColors.accentAmber,
                          ),
                        ],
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
