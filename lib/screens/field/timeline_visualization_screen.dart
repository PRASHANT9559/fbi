/// Port of the Kotlin/Compose `TimelineVisualizationScreen`.
///
/// DEMO SCREEN: the chronology below is local, illustrative data — not real
/// intelligence and not backed by any live data source.
library;

import 'package:flutter/material.dart';
import 'package:fbi_intel/theme/app_icons.dart';
import 'package:fbi_intel/theme/fbi_theme.dart';

enum _TimelineIcon { phone, person, location, business }

class _TimelineEvent {
  const _TimelineEvent({
    required this.year,
    required this.title,
    required this.detail,
    required this.icon,
    this.isAlert = false,
    this.badgeText,
  });

  final String year;
  final String title;
  final String detail;
  final _TimelineIcon icon;
  final bool isAlert;
  final String? badgeText;
}

const List<_TimelineEvent> _events = <_TimelineEvent>[
  _TimelineEvent(
    year: '2015',
    title: 'Initial Telecom Provisioning',
    detail: 'Primary MSISDN (Jio) registered at Delhi Saket address',
    icon: _TimelineIcon.phone,
  ),
  _TimelineEvent(
    year: '2017',
    title: 'Secondary MSISDN Acquisition',
    detail: 'Secondary line (Airtel) registered under same Aadhaar',
    icon: _TimelineIcon.phone,
  ),
  _TimelineEvent(
    year: '2019',
    title: 'Digital Footprint Expansion',
    detail: 'Registered rajesh.k85@gmail.com, Instagram & Telegram profiles',
    icon: _TimelineIcon.person,
  ),
  _TimelineEvent(
    year: '2020',
    title: 'Inter-State Geographic Migration',
    detail: 'Relocated from Delhi NCR to Lucknow Hazratganj',
    icon: _TimelineIcon.location,
    isAlert: true,
    badgeText: 'MIGRATION',
  ),
  _TimelineEvent(
    year: '2022',
    title: 'Commercial Asset Incorporation',
    detail: 'Vehicle registered (UP42 AB 1234) and GST entity incorporated',
    icon: _TimelineIcon.business,
  ),
  _TimelineEvent(
    year: '2024',
    title: 'Secondary Western Migration',
    detail: 'New address record in Mumbai MMR with high-value device upgrade',
    icon: _TimelineIcon.location,
    isAlert: true,
    badgeText: 'MIGRATION',
  ),
];

Widget _eventIcon(_TimelineIcon icon, Color color) {
  switch (icon) {
    case _TimelineIcon.phone:
      return Icon(Icons.phone, size: 20, color: color);
    case _TimelineIcon.person:
      return SvgIcon(name: AppIcons.user, size: 20, color: color);
    case _TimelineIcon.location:
      return Icon(Icons.location_on, size: 20, color: color);
    case _TimelineIcon.business:
      return Icon(Icons.business, size: 20, color: color);
  }
  return const SizedBox.shrink();
}

class TimelineVisualizationScreen extends StatelessWidget {
  const TimelineVisualizationScreen({super.key, this.onBack});

  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[
      const TacticalCollisionAlert(
        title: 'FREQUENT MULTI-STATE MIGRATION',
        message:
            '3 major inter-state relocations in 5 years with sudden commercial entity incorporation in 2022.',
        badgeText: 'LONGITUDINAL PATTERN',
        isCrimson: false,
      ),
      TacticalCard(
        borderColor: FbiColors.accentCyan,
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'RAJESH KUMAR',
                    style: FbiText.titleMedium.copyWith(
                      fontWeight: FontWeight.bold,
                      color: FbiColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Primary Target · 9-Year Historical Span Mapped',
                    style: FbiText.bodySmall.copyWith(
                      color: FbiColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const TacticalBadge(
              text: '9 YEARS MAPPED',
              color: FbiColors.accentCyan,
            ),
          ],
        ),
      ),
      for (final event in _events)
        TacticalCard(
          borderColor: event.isAlert
              ? FbiColors.alertCrimson.withValues(alpha: 0.5)
              : FbiColors.surfaceHighlight,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _eventIcon(
                event.icon,
                event.isAlert ? FbiColors.alertCrimson : FbiColors.accentCyan,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          event.year,
                          style: FbiText.labelSmall.copyWith(
                            fontWeight: FontWeight.bold,
                            color: FbiColors.accentCyan,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            event.title,
                            style: FbiText.titleMedium.copyWith(
                              fontWeight: FontWeight.bold,
                              color: FbiColors.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      event.detail,
                      style: FbiText.bodySmall.copyWith(
                        color: FbiColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (event.badgeText != null) ...[
                const SizedBox(width: 8),
                TacticalBadge(
                  text: event.badgeText!,
                  color: FbiColors.alertCrimson,
                ),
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
              title: 'TARGET LIFE & MIGRATION CHRONOLOGY',
              subtitle: 'Longitudinal Entity Evolution (2015–2024)',
              onBack: onBack,
              actions: const [
                TacticalBadge(
                  text: '6 EVENTS MAPPED',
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
