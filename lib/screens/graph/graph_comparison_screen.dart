/// DEMO screen: syndicate overlay / case network intersect.
/// Ported 1:1 from `GraphComparisonScreen.kt`. All cases below are demo data.
library;

import 'package:flutter/material.dart';

import 'package:fbi_intel/theme/fbi_theme.dart';

class _IntersectItem {
  const _IntersectItem({
    required this.title,
    required this.detail,
    required this.isMonospace,
  });

  final String title;
  final String detail;
  final bool isMonospace;
}

const List<_IntersectItem> _demoIntersections = <_IntersectItem>[
  _IntersectItem(
    title: 'SIM Identifier 9111111111',
    detail: 'Active burner utilized in both operational syndicates',
    isMonospace: true,
  ),
  _IntersectItem(
    title: 'MG Road, Hazratganj, Lucknow',
    detail: 'Shared drop address registered across 2 logistics firms',
    isMonospace: false,
  ),
  _IntersectItem(
    title: 'Father Name: Mohammad Ismail',
    detail: 'Exact match found on KYC records for secondary suspects',
    isMonospace: false,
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

class GraphComparisonScreen extends StatelessWidget {
  const GraphComparisonScreen({super.key, this.onBack, this.onViewOverlay});

  final VoidCallback? onBack;
  final VoidCallback? onViewOverlay;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            TacticalHeader(
              title: 'SYNDICATE OVERLAY',
              subtitle: 'Case Network Intersect & Intersection Matrix',
              onBack: onBack,
              actions: <Widget>[
                TacticalBadge(
                  text: '6 COMMON NODES',
                  color: FbiColors.successGreen,
                ),
              ],
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(
                  horizontal: FbiSpacing.spaceMd,
                  vertical: 8,
                ),
                itemCount: 3,
                separatorBuilder: (BuildContext context, int index) =>
                    const SizedBox(height: 14),
                itemBuilder: (BuildContext context, int index) {
                  if (index == 0) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const Expanded(
                          child: _CaseSummaryCard(
                            title: 'OPERATION DELTA',
                            subtitle: 'Case Ref: DL-2026-081',
                            nodeCount: '45 ENTITIES',
                            edgeCount: '78 RELATIONS',
                            accentColor: FbiColors.accentCyan,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: _CaseSummaryCard(
                            title: 'OPERATION OMEGA',
                            subtitle: 'Case Ref: UP-2026-144',
                            nodeCount: '38 ENTITIES',
                            edgeCount: '62 RELATIONS',
                            accentColor: FbiColors.infoBlue,
                          ),
                        ),
                      ],
                    );
                  }
                  if (index == 1) {
                    return TacticalCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: <Widget>[
                              Text(
                                'INTERSECTED ENTITIES',
                                style: FbiText.titleMedium.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(width: 8),
                              const TacticalBadge(
                                text: 'CRITICAL LINK',
                                color: FbiColors.alertCrimson,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          for (final _IntersectItem item in _demoIntersections) ...<Widget>[
                            _IntersectRow(item: item),
                            const SizedBox(height: 10),
                          ],
                        ],
                      ),
                    );
                  }
                  return TacticalButton(
                    text: 'Launch Overlay Topology Canvas',
                    icon: Icons.layers,
                    isPrimary: true,
                    expand: true,
                    onClick: () {
                      if (onViewOverlay != null) {
                        onViewOverlay!.call();
                      } else {
                        _showModuleNotConnected(context);
                      }
                    },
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

class _CaseSummaryCard extends StatelessWidget {
  const _CaseSummaryCard({
    required this.title,
    required this.subtitle,
    required this.nodeCount,
    required this.edgeCount,
    required this.accentColor,
  });

  final String title;
  final String subtitle;
  final String nodeCount;
  final String edgeCount;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return TacticalCard(
      borderColor: accentColor.withValues(alpha: 0.5),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          TacticalBadge(text: title, color: accentColor),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: FbiText.bodySmall.copyWith(color: FbiColors.textSecondary),
          ),
          const SizedBox(height: 6),
          Text(
            nodeCount,
            style: FbiText.titleMedium.copyWith(
              fontFamily: 'monospace',
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            edgeCount,
            style: FbiText.bodySmall.copyWith(fontFamily: 'monospace'),
          ),
        ],
      ),
    );
  }
}

class _IntersectRow extends StatelessWidget {
  const _IntersectRow({required this.item});

  final _IntersectItem item;

  @override
  Widget build(BuildContext context) {
    return TacticalCard(
      shape: FbiShapes.small,
      backgroundColor: FbiColors.surfaceElevated,
      borderColor: FbiColors.surfaceHighlight,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            item.title,
            style: FbiText.bodyMedium.copyWith(
              fontFamily: item.isMonospace ? 'monospace' : null,
              fontWeight: FontWeight.w600,
              color: FbiColors.accentCyan,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            item.detail,
            style: FbiText.bodySmall.copyWith(color: FbiColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
