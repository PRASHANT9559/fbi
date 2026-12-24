/// Demo UPI financial-flow / loop-detector screen ported from Kotlin/Compose.
/// All data shown here is illustrative demo data, not real intelligence.
library;

import 'package:flutter/material.dart';

import 'package:fbi_intel/theme/fbi_theme.dart';

class _UpiTransaction {
  const _UpiTransaction({
    required this.fromVpa,
    required this.toVpa,
    required this.amount,
    this.alertType,
    this.isCircular = false,
  });

  final String fromVpa;
  final String toVpa;
  final String amount;
  final String? alertType;
  final bool isCircular;
}

class UpiFlowScreen extends StatelessWidget {
  const UpiFlowScreen({super.key, this.onBack});

  final VoidCallback? onBack;

  static const List<_UpiTransaction> _txns = <_UpiTransaction>[
    _UpiTransaction(
      fromVpa: 'rajesh@ybl',
      toVpa: 'amit@okaxis',
      amount: '₹50,000',
    ),
    _UpiTransaction(
      fromVpa: 'amit@okaxis',
      toVpa: 'xyz.corp@paytm',
      amount: '₹25,000',
      alertType: 'UNKNOWN BENEFICIARY',
    ),
    _UpiTransaction(
      fromVpa: 'amit@okaxis',
      toVpa: 'suresh@ybl',
      amount: '₹20,000',
    ),
    _UpiTransaction(
      fromVpa: 'suresh@ybl',
      toVpa: 'rajesh@ybl',
      amount: '₹30,000',
      alertType: 'CIRCULAR LOOP',
      isCircular: true,
    ),
    _UpiTransaction(
      fromVpa: 'rajesh@ybl',
      toVpa: 'priya@upi',
      amount: '₹10,000',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final sections = <Widget>[
      const TacticalCollisionAlert(
        title: 'CLOSED LOOP / CIRCULAR TRANSACTION IDENTIFIED',
        message:
            'Fund flow cycle: Rajesh → Amit → Suresh → Rajesh (₹30,000 loopback within 48h).',
        badgeText: 'WASH TRADING TRIPWIRE',
        isCrimson: true,
      ),
      for (final txn in _txns) ...[
        TacticalCard(
          borderColor: txn.isCircular
              ? FbiColors.alertCrimson.withValues(alpha: 0.5)
              : FbiColors.surfaceHighlight,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(
                      txn.isCircular ? Icons.sync : Icons.arrow_forward,
                      size: 20,
                      color: txn.isCircular
                          ? FbiColors.alertCrimson
                          : FbiColors.accentCyan,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${txn.fromVpa} → ${txn.toVpa}',
                            style: FbiText.bodyMedium.copyWith(
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.w600,
                              color: FbiColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            txn.amount,
                            style: FbiText.titleMedium.copyWith(
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.bold,
                              color: txn.isCircular
                                  ? FbiColors.alertCrimson
                                  : FbiColors.successGreen,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (txn.alertType != null) ...[
                const SizedBox(width: 8),
                TacticalBadge(
                  text: txn.alertType!,
                  color: FbiColors.alertCrimson,
                ),
              ],
            ],
          ),
        ),
      ],
    ];

    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'UPI FINANCIAL FLOW & LOOP DETECTOR',
              subtitle: 'Automated Transaction Topology & Circular Fund Tracker',
              onBack: onBack,
              actions: const [
                TacticalBadge(
                  text: 'CIRCULAR FLOW DETECTED',
                  color: FbiColors.alertCrimson,
                ),
              ],
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(
                  horizontal: FbiSpacing.spaceMd,
                  vertical: 8,
                ),
                itemCount: sections.length,
                separatorBuilder: (context, index) => const SizedBox(height: 14),
                itemBuilder: (context, index) => sections[index],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
