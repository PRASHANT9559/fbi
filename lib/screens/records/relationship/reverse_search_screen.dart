/// DEMO screen: reverse geo/ID lookup.
/// Ported 1:1 from `ReverseSearchScreen.kt`. All results below are demo data.
library;

import 'package:flutter/material.dart';

import 'package:fbi_intel/theme/fbi_theme.dart';

class _ReverseResult {
  const _ReverseResult({
    required this.name,
    required this.mobile,
    required this.relation,
    this.isFlagged = false,
  });

  final String name;
  final String mobile;
  final String relation;
  final bool isFlagged;
}

const List<_ReverseResult> _demoResults = <_ReverseResult>[
  _ReverseResult(
    name: 'Rajesh Kumar',
    mobile: '9876543210',
    relation: 'Target Person',
    isFlagged: true,
  ),
  _ReverseResult(
    name: 'Priya Kumari',
    mobile: '9876543211',
    relation: 'Spouse / Alt Contact',
  ),
  _ReverseResult(
    name: 'Amit Kumar',
    mobile: '9876543212',
    relation: 'Brother / Same Father',
  ),
  _ReverseResult(
    name: 'Neha Kumari',
    mobile: '9876543213',
    relation: 'Tenant',
  ),
  _ReverseResult(
    name: 'Vikas Kumar',
    mobile: '9876543214',
    relation: 'Registered SIM Holder',
  ),
  _ReverseResult(
    name: 'Sunita Devi',
    mobile: '9876543215',
    relation: 'Mother',
  ),
  _ReverseResult(
    name: 'Ramesh Kumar',
    mobile: '9876543216',
    relation: 'Accomplice / Co-Borrower',
    isFlagged: true,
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

class ReverseSearchScreen extends StatefulWidget {
  const ReverseSearchScreen({super.key, this.onBack, this.onSearch});

  final VoidCallback? onBack;
  final VoidCallback? onSearch;

  @override
  State<ReverseSearchScreen> createState() => _ReverseSearchScreenState();
}

class _ReverseSearchScreenState extends State<ReverseSearchScreen> {
  late final TextEditingController _queryController = TextEditingController(
    text: 'Block-52, Aali Village, South Delhi',
  );

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            TacticalHeader(
              title: 'REVERSE GEO/ID LOOKUP',
              subtitle: 'Find All Persons Linked to Address, Father or Entity',
              onBack: widget.onBack,
              actions: <Widget>[
                TacticalBadge(
                  text: '${_demoResults.length} MATCHES',
                  color: FbiColors.accentCyan,
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: FbiSpacing.spaceMd),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52),
                child: TextField(
                  controller: _queryController,
                  onChanged: (_) => setState(() {}),
                  cursorColor: FbiColors.accentCyan,
                  style: FbiText.bodyLarge.copyWith(color: FbiColors.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'Enter Address, Father Name, PAN or Email...',
                    hintStyle:
                        FbiText.bodyLarge.copyWith(color: FbiColors.textMuted),
                    filled: true,
                    fillColor: FbiColors.surfacePrimary,
                    prefixIcon: const Icon(
                      Icons.location_on,
                      size: 20,
                      color: FbiColors.accentCyan,
                    ),
                    suffixIcon: _queryController.text.isNotEmpty
                        ? IconButton(
                            tooltip: 'Clear search',
                            onPressed: () {
                              setState(() {
                                _queryController.clear();
                              });
                            },
                            icon: const Icon(
                              Icons.clear,
                              size: 18,
                              color: FbiColors.textSecondary,
                            ),
                          )
                        : null,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: FbiShapes.medium,
                      borderSide:
                          const BorderSide(color: FbiColors.surfaceHighlight),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: FbiShapes.medium,
                      borderSide:
                          const BorderSide(color: FbiColors.surfaceHighlight),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: FbiShapes.medium,
                      borderSide:
                          const BorderSide(color: FbiColors.accentCyan),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: FbiSpacing.spaceMd),
              child: TacticalButton(
                text: 'Execute Deep Reverse Address Query',
                icon: Icons.search,
                isPrimary: true,
                expand: true,
                onClick: () {
                  if (widget.onSearch != null) {
                    widget.onSearch!.call();
                  } else {
                    _showModuleNotConnected(context);
                  }
                },
              ),
            ),
            const SizedBox(height: 12),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: FbiSpacing.spaceMd),
              child: TacticalCollisionAlert(
                title: 'POTENTIAL SAFE-HOUSE PATTERN',
                message:
                    '7 active subscribers mapped to a single 60 sq. yard residential address.',
                badgeText: 'HIGH DENSITY CLUSTER',
                isCrimson: false,
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(
                  horizontal: FbiSpacing.spaceMd,
                  vertical: 4,
                ),
                itemCount: _demoResults.length,
                separatorBuilder: (BuildContext context, int index) =>
                    const SizedBox(height: 10),
                itemBuilder: (BuildContext context, int index) {
                  final _ReverseResult result = _demoResults[index];
                  final Color avatarBackground = result.isFlagged
                      ? FbiColors.alertCrimson.withValues(alpha: 0.2)
                      : FbiColors.surfaceElevated;
                  final Color avatarForeground = result.isFlagged
                      ? FbiColors.alertCrimson
                      : FbiColors.accentCyan;
                  return TacticalCard(
                    borderColor: result.isFlagged
                        ? FbiColors.alertCrimson.withValues(alpha: 0.5)
                        : FbiColors.surfaceHighlight,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Flexible(
                          child: Row(
                            children: <Widget>[
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: avatarBackground,
                                ),
                                child: Icon(
                                  Icons.person,
                                  size: 20,
                                  color: avatarForeground,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Flexible(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      result.name,
                                      style: FbiText.titleMedium.copyWith(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      '${result.mobile} • ${result.relation}',
                                      style: FbiText.bodySmall.copyWith(
                                        fontFamily: 'monospace',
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
                          text: result.isFlagged ? 'ALERT' : 'MAPPED',
                          color: result.isFlagged
                              ? FbiColors.alertCrimson
                              : FbiColors.successGreen,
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
