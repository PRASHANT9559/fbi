import 'package:flutter/material.dart';

import 'package:fbi_intel/theme/app_icons.dart';
import 'package:fbi_intel/theme/fbi_theme.dart';

/// Demo-only Predictive Link Inference screen, ported from the Kotlin/Compose client.
/// No live inference engine is connected in this build.
void _actOrNotify(BuildContext context, VoidCallback? callback) {
  if (callback != null) {
    callback();
    return;
  }
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: Text('This module is not connected in this build.')),
  );
}

class PredictiveLinkScreen extends StatelessWidget {
  const PredictiveLinkScreen({
    super.key,
    this.onBack,
    this.onAddToGraph,
    this.onDismiss,
  });

  final VoidCallback? onBack;
  final VoidCallback? onAddToGraph;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'AI PREDICTIVE LINK INFERENCE',
              subtitle: 'Graph Neural Network & Heuristic Link Prediction',
              onBack: onBack,
              actions: [
                const TacticalBadge(
                  text: '78% INFERRED PROBABILITY',
                  color: FbiColors.accentCyan,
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
                    title: 'HYPOTHESIS LINK CANDIDATE',
                    message:
                        'No direct call observed between Subject A & B, but secondary attribute convergence strongly indicates syndicate nexus.',
                    badgeText: 'GNN INFERENCE',
                    isCrimson: false,
                  ),
                  const SizedBox(height: 14),

                  // Target Pair Topology Card
                  TacticalCard(
                    borderColor: FbiColors.accentCyan,
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Column(
                          children: [
                            const TacticalBadge(
                              text: 'PRIMARY TARGET',
                              color: FbiColors.alertCrimson,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Rajesh Kumar',
                              style: FbiText.titleMedium.copyWith(
                                fontWeight: FontWeight.bold,
                                color: FbiColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        const SvgIcon(
                          name: AppIcons.link,
                          size: 28,
                          color: FbiColors.accentCyan,
                          contentDescription: 'Predicted Edge',
                        ),
                        Column(
                          children: [
                            const TacticalBadge(
                              text: 'INFERRED NODE',
                              color: FbiColors.infoBlue,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Suresh Sharma',
                              style: FbiText.titleMedium.copyWith(
                                fontWeight: FontWeight.bold,
                                color: FbiColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Inferred Convergence Factors
                  TacticalCard(
                    borderColor: FbiColors.surfaceHighlight,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'CONVERGENCE CORRELATION FACTORS',
                          style: FbiText.labelSmall.copyWith(
                            color: FbiColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        const _FactorRow(
                          title: 'Telecom Circle Affinity',
                          detail:
                              'Both MSISDNs provisioned in UP East Circle in identical month',
                        ),
                        const SizedBox(height: 10),
                        const _FactorRow(
                          title: 'Adjacent Spatial Pincodes',
                          detail:
                              'Delhi Saket (110017) and Aali (110019) concurrent cell pings',
                        ),
                        const SizedBox(height: 10),
                        const _FactorRow(
                          title: 'Patronymic & KYC Similarity',
                          detail:
                              'Shared father name phonetic match (Ram Kumar / Ram S.)',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Action Buttons (48dp height minimum)
                  Row(
                    children: [
                      Expanded(
                        child: TacticalButton(
                          text: 'Dismiss',
                          icon: Icons.close,
                          isPrimary: false,
                          expand: true,
                          onClick: () => _actOrNotify(context, onDismiss),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TacticalButton(
                          text: 'Add Edge to Graph',
                          icon: Icons.hub,
                          expand: true,
                          onClick: () => _actOrNotify(context, onAddToGraph),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FactorRow extends StatelessWidget {
  const _FactorRow({required this.title, required this.detail});

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return TacticalCard(
      shape: FbiShapes.small,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: FbiText.bodyMedium.copyWith(
              fontWeight: FontWeight.w600,
              color: FbiColors.accentCyan,
            ),
          ),
          Text(
            detail,
            style: FbiText.bodySmall.copyWith(color: FbiColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
