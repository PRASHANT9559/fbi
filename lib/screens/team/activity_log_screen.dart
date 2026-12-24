/// Port of the Kotlin/Compose `ActivityLogScreen`.
///
/// DEMO SCREEN: every record below is local, illustrative data — not real
/// intelligence and not backed by any live data source.
library;

import 'package:flutter/material.dart';
import 'package:fbi_intel/theme/app_icons.dart';
import 'package:fbi_intel/theme/fbi_theme.dart';

enum _ActivityIcon { search, bookmark, edit, warning }

class _Activity {
  const _Activity({
    required this.time,
    required this.actor,
    required this.action,
    required this.detail,
    required this.icon,
    required this.color,
  });

  final String time;
  final String actor;
  final String action;
  final String detail;
  final _ActivityIcon icon;
  final Color color;
}

const List<_Activity> _activities = <_Activity>[
  _Activity(
    time: '14:23:04',
    actor: 'Agent Alpha',
    action: 'QUERY',
    detail: '9876543210 across shards',
    icon: _ActivityIcon.search,
    color: FbiColors.accentCyan,
  ),
  _Activity(
    time: '14:25:12',
    actor: 'Agent Alpha',
    action: 'PINNED',
    detail: 'Rajesh Kumar attached to Case #7 (Delta)',
    icon: _ActivityIcon.bookmark,
    color: FbiColors.accentAmber,
  ),
  _Activity(
    time: '14:30:45',
    actor: 'Agent Beta',
    action: 'QUERY',
    detail: 'Address reverse lookup: Block 52 Aali',
    icon: _ActivityIcon.search,
    color: FbiColors.accentCyan,
  ),
  _Activity(
    time: '14:32:19',
    actor: 'Agent Beta',
    action: 'MODIFIED',
    detail: 'Record #456 added verified alias',
    icon: _ActivityIcon.edit,
    color: FbiColors.successGreen,
  ),
  _Activity(
    time: '14:35:02',
    actor: 'Automated Watchdog',
    action: 'COLLISION',
    detail: 'Agent Alpha query intersected Agent Beta active watchlist',
    icon: _ActivityIcon.warning,
    color: FbiColors.alertCrimson,
  ),
];

Widget _activityIcon(_ActivityIcon icon, Color color, String label) {
  switch (icon) {
    case _ActivityIcon.search:
      return SvgIcon(
        name: AppIcons.search,
        size: 20,
        color: color,
        contentDescription: label,
      );
    case _ActivityIcon.bookmark:
      return Icon(Icons.bookmark, size: 20, color: color, semanticLabel: label);
    case _ActivityIcon.edit:
      return Icon(Icons.edit, size: 20, color: color, semanticLabel: label);
    case _ActivityIcon.warning:
      return Icon(
        Icons.warning_amber_rounded,
        size: 20,
        color: color,
        semanticLabel: label,
      );
  }
  return const SizedBox.shrink();
}

class ActivityLogScreen extends StatelessWidget {
  const ActivityLogScreen({super.key, this.onBack});

  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'OPERATIONAL AUDIT TRAIL',
              subtitle: 'Cryptographically Signed Chain-of-Custody Log',
              onBack: onBack,
              actions: const [
                TacticalBadge(
                  text: 'TAMPER-PROOF',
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
                itemCount: _activities.length,
                separatorBuilder: (context, index) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final activity = _activities[index];
                  return TacticalCard(
                    borderColor: activity.color.withValues(alpha: 0.4),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              _activityIcon(
                                activity.icon,
                                activity.color,
                                activity.action,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            activity.actor,
                                            style: FbiText.titleMedium.copyWith(
                                              fontWeight: FontWeight.bold,
                                              color: FbiColors.textPrimary,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          activity.time,
                                          style: FbiText.bodySmall.copyWith(
                                            fontFamily: 'monospace',
                                            color: FbiColors.textMuted,
                                          ),
                                          maxLines: 1,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      activity.detail,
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
                        const SizedBox(width: 8),
                        TacticalBadge(
                          text: activity.action,
                          color: activity.color,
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
