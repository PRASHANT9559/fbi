/// Faithful port of the Kotlin `CaseBoardScreen` — Whiteboard / Activity Log /
/// Case Tasks tabs, positioned nodes, links, FAB and export/share actions.
library;

import 'package:flutter/material.dart';

import 'package:fbi_intel/theme/fbi_theme.dart';

class _CaseNode {
  const _CaseNode({
    required this.id,
    required this.label,
    required this.type,
    required this.color,
    required this.x,
    required this.y,
  });

  final String id;
  final String label;
  final String type;
  final Color color;
  final double x;
  final double y;
}

class _CaseLink {
  const _CaseLink(this.from, this.to, this.label, this.type);

  final String from;
  final String to;
  final String label;
  final String type;
}

const List<_CaseLink> _links = [
  _CaseLink('n1', 'n2', 'Same Alt Number', 'confirmed'),
  _CaseLink('n1', 'n3', 'Same Address', 'confirmed'),
  _CaseLink('n2', 'n4', 'Family Link', 'hypothesis'),
];

const List<String> _activities = [
  '14:23 — Agent Alpha added Rajesh Kumar to board',
  '14:25 — Linked Suresh Sharma (Same Alt Number)',
  '14:30 — Attached encrypted audio note to Amit K.',
  '14:32 — Exported encrypted case dossier PDF',
  '14:35 — Multi-hop Watchlist collision detected',
];

class CaseBoardScreen extends StatefulWidget {
  const CaseBoardScreen({
    super.key,
    this.onBack,
    this.caseName = 'Operation Delta',
    this.onAddNode,
    this.onAddLink,
    this.onExportCase,
    this.onShareCase,
  });

  final VoidCallback? onBack;
  final String caseName;
  final VoidCallback? onAddNode;
  final VoidCallback? onAddLink;
  final VoidCallback? onExportCase;
  final VoidCallback? onShareCase;

  @override
  State<CaseBoardScreen> createState() => _CaseBoardScreenState();
}

class _CaseBoardScreenState extends State<CaseBoardScreen> {
  late List<_CaseNode> _nodes;
  String _selectedTab = 'Board'; // Board | Activity | Tasks
  final List<bool> _tasks = [true, true, false, false];
  static const _taskLabels = [
    'Verify SIM swap for 9876543210',
    'Check CDR tower logs for last 30 days',
    'Surveillance at Block-52 address',
    'Interview key witness Suresh Sharma',
  ];

  @override
  void initState() {
    super.initState();
    _nodes = const [
      _CaseNode(id: 'n1', label: 'Rajesh Kumar', type: 'suspect', color: FbiColors.alertCrimson, x: 40, y: 60),
      _CaseNode(id: 'n2', label: 'Suresh Sharma', type: 'witness', color: FbiColors.successGreen, x: 190, y: 30),
      _CaseNode(id: 'n3', label: 'Amit K.', type: 'person_of_interest', color: FbiColors.accentAmber, x: 30, y: 210),
      _CaseNode(id: 'n4', label: 'Priya K.', type: 'victim', color: FbiColors.accentCyan, x: 190, y: 230),
    ];
  }

  void _addNode() {
    final id = 'n_${DateTime.now().millisecondsSinceEpoch % 1000}';
    setState(() {
      _nodes = [
        ..._nodes,
        _CaseNode(
          id: id,
          label: 'New Intel Record',
          type: 'person_of_interest',
          color: FbiColors.accentCyan,
          x: 110,
          y: 130,
        ),
      ];
    });
    widget.onAddNode?.call();
  }

  Widget _tab(String text, IconData icon, String value) {
    return Expanded(
      child: TacticalChip(
        text: text,
        icon: icon,
        isSelected: _selectedTab == value,
        onClick: () => setState(() => _selectedTab = value),
      ),
    );
  }

  Widget _board() {
    return TacticalCard(
      padding: EdgeInsets.zero,
      child: Stack(
        children: [
          Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < 4; i++)
                Container(
                  height: 1,
                  color: FbiColors.surfaceHighlight.withValues(alpha: 0.5),
                ),
            ],
          ),
          for (final node in _nodes)
            Positioned(
              left: node.x,
              top: node.y,
              child: GestureDetector(
                onTap: () {},
                child: Container(
                  constraints: const BoxConstraints(minWidth: 110, minHeight: 48),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: FbiColors.surfaceElevated,
                    borderRadius: FbiShapes.medium,
                    border: Border.all(color: node.color, width: 1.5),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        node.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: FbiText.titleMedium.copyWith(fontWeight: FontWeight.bold),
                      ),
                      TacticalBadge(text: node.type, color: node.color),
                    ],
                  ),
                ),
              ),
            ),
          Positioned(
            right: 16,
            bottom: 16,
            child: FloatingActionButton(
              onTap: _addNode,
              backgroundColor: FbiColors.accentCyan,
              foregroundColor: FbiColors.textInverse,
              child: const Icon(Icons.add, semanticLabel: 'Add Intel Node to Case Canvas'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _activity() {
    return TacticalCard(
      padding: const EdgeInsets.all(16),
      child: ListView.separated(
        itemCount: _activities.length,
        separatorBuilder: (context, index) => const SizedBox(height: 12),
        itemBuilder: (context, index) => Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Icon(Icons.check_circle, size: 16, color: FbiColors.accentCyan),
            const SizedBox(width: 10),
            Expanded(
              child: Text(_activities[index], style: FbiText.bodyMedium),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tasks() {
    return TacticalCard(
      padding: const EdgeInsets.all(16),
      child: ListView.separated(
        itemCount: _taskLabels.length,
        separatorBuilder: (context, index) => const SizedBox(height: 8),
        itemBuilder: (context, index) => Row(
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: Checkbox(
                value: _tasks[index],
                onChanged: (value) {
                  setState(() => _tasks[index] = value ?? false);
                },
                activeColor: FbiColors.accentCyan,
                checkColor: FbiColors.textInverse,
                side: const BorderSide(color: FbiColors.textSecondary),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _taskLabels[index],
                style: FbiText.bodyLarge.copyWith(
                  color: _tasks[index] ? FbiColors.textMuted : FbiColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Column(
          children: [
            TacticalHeader(
              title: widget.caseName,
              subtitle: 'Operation Active • ${_nodes.length} Nodes Linked',
              onBack: widget.onBack,
              actions: [
                TacticalBadge(text: '${_nodes.length} ENTITIES', color: FbiColors.accentCyan),
              ],
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  _tab('Whiteboard', Icons.dashboard, 'Board'),
                  const SizedBox(width: 8),
                  _tab('Activity Log', Icons.history, 'Activity'),
                  const SizedBox(width: 8),
                  _tab('Case Tasks', Icons.assignment, 'Tasks'),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _selectedTab == 'Board'
                    ? _board()
                    : _selectedTab == 'Activity'
                        ? _activity()
                        : _tasks(),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TacticalButton(
                      text: 'Export PDF',
                      icon: Icons.description,
                      isPrimary: false,
                      onClick: () => widget.onExportCase?.call(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TacticalButton(
                      text: 'Share Case',
                      icon: Icons.share,
                      isPrimary: false,
                      onClick: () => widget.onShareCase?.call(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TacticalButton(
                      text: 'Add Node',
                      icon: Icons.add,
                      onClick: _addNode,
                    ),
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
