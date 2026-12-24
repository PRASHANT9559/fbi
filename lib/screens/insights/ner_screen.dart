import 'package:flutter/material.dart';

import 'package:fbi_intel/theme/fbi_theme.dart';

/// Demo-only Named Entity Recognition screen, ported from the Kotlin/Compose client.
/// No live offline ML extraction is connected in this build.
void _actOrNotify(BuildContext context, VoidCallback? callback) {
  if (callback != null) {
    callback();
    return;
  }
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: Text('This module is not connected in this build.')),
  );
}

const _demoInput =
    'Subject Rajesh Kumar seen leaving Block-52 Aali Village in black SUV UP42 AB 1234. Called +919876543210 regarding payment to SBI account.';

class NERScreen extends StatefulWidget {
  const NERScreen({
    super.key,
    this.onBack,
    this.onExtract,
    this.onSearchAll,
    this.onAddToCase,
    this.onCreateRecord,
  });

  final VoidCallback? onBack;
  final VoidCallback? onExtract;
  final VoidCallback? onSearchAll;
  final VoidCallback? onAddToCase;
  final VoidCallback? onCreateRecord;

  @override
  State<NERScreen> createState() => _NERScreenState();
}

class _NERScreenState extends State<NERScreen> {
  late final TextEditingController _inputController;

  @override
  void initState() {
    super.initState();
    _inputController = TextEditingController(text: _demoInput);
  }

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: 'NAMED ENTITY RECOGNITION (NER)',
              subtitle: 'Automated Free-Text Intelligence Extraction',
              onBack: widget.onBack,
              actions: [
                TacticalBadge(
                  text: '${_entities.length} ENTITIES',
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
                  SizedBox(
                    height: 110,
                    child: TextField(
                      controller: _inputController,
                      maxLines: null,
                      expands: true,
                      textAlignVertical: TextAlignVertical.top,
                      cursorColor: FbiColors.accentCyan,
                      style: FbiText.bodyLarge.copyWith(
                        color: FbiColors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText:
                            'Paste surveillance narrative, FIR excerpt, interrogation note...',
                        hintStyle: FbiText.bodyLarge.copyWith(
                          color: FbiColors.textMuted,
                        ),
                        filled: true,
                        fillColor: FbiColors.surfacePrimary,
                        contentPadding: const EdgeInsets.all(12),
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
                  const SizedBox(height: 14),
                  TacticalButton(
                    text: 'Extract Named Entities (Offline ML)',
                    icon: Icons.auto_awesome,
                    expand: true,
                    onClick: () => _actOrNotify(context, widget.onExtract),
                  ),
                  for (var i = 0; i < _entities.length; i++) ...[
                    if (i > 0) const SizedBox(height: 14),
                    _EntityCard(entity: _entities[i]),
                  ],
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: TacticalButton(
                          text: 'Search All',
                          icon: Icons.search,
                          isPrimary: false,
                          expand: true,
                          onClick: () =>
                              _actOrNotify(context, widget.onSearchAll),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TacticalButton(
                          text: 'Add to Case',
                          icon: Icons.bookmark_add,
                          isPrimary: false,
                          expand: true,
                          onClick: () =>
                              _actOrNotify(context, widget.onAddToCase),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TacticalButton(
                          text: 'New Record',
                          icon: Icons.add,
                          expand: true,
                          onClick: () =>
                              _actOrNotify(context, widget.onCreateRecord),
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

class _EntityCard extends StatelessWidget {
  const _EntityCard({required this.entity});

  final _Entity entity;

  @override
  Widget build(BuildContext context) {
    return TacticalCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Row(
              children: [
                Icon(entity.icon, size: 20, color: FbiColors.accentCyan),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entity.category,
                        style: FbiText.labelSmall.copyWith(
                          color: FbiColors.textSecondary,
                        ),
                      ),
                      Text(
                        entity.value,
                        style: FbiText.titleMedium.copyWith(
                          fontFamily:
                              entity.isMonospace ? 'monospace' : null,
                          fontWeight: FontWeight.bold,
                          color: FbiColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const TacticalBadge(text: 'PARSED', color: FbiColors.successGreen),
        ],
      ),
    );
  }
}

class _Entity {
  const _Entity({
    required this.icon,
    required this.category,
    required this.value,
    this.isMonospace = false,
  });

  final IconData icon;
  final String category;
  final String value;
  final bool isMonospace;
}

const _entities = <_Entity>[
  _Entity(
    icon: Icons.person,
    category: 'TARGET PERSON',
    value: 'Rajesh Kumar',
  ),
  _Entity(
    icon: Icons.location_on,
    category: 'LOCATION',
    value: 'Block-52, Aali Village, Delhi',
  ),
  _Entity(
    icon: Icons.directions_car,
    category: 'VEHICLE REG',
    value: 'UP42 AB 1234',
    isMonospace: true,
  ),
  _Entity(
    icon: Icons.phone,
    category: 'TELECOM MSISDN',
    value: '+919876543210',
    isMonospace: true,
  ),
];
