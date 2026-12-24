/// Port of the Kotlin `GraphScreen`. Nodes and edges are resolved by the
/// Rust engine from identity_links + family_relationships — nothing is drawn
/// from demo data.
library;

import 'package:flutter/material.dart';

import 'package:fbi_intel/data/offline/fbi_repository.dart';
import 'package:fbi_intel/models/record.dart';
import 'package:fbi_intel/theme/app_icons.dart';
import 'package:fbi_intel/theme/fbi_theme.dart';
import 'package:fbi_intel/core/result.dart';

const Set<String> _femaleRelations = {
  'mother', 'daughter', 'behen', 'chachi', 'mami', 'bua', 'mausi',
  'bhatiji', 'bhanji', 'bahu', 'saas', 'sali', 'wife',
};
const Set<String> _maleRelations = {
  'father', 'son', 'bhai', 'chacha', 'mama', 'phupha', 'mausa',
  'bhatija', 'bhanja', 'sasur', 'jija', 'devar', 'husband',
};

class GraphScreen extends StatefulWidget {
  const GraphScreen({
    super.key,
    this.uid = -1,
    this.onBack,
    this.onHopChange,
    this.onCommunityView,
    this.onTemporalView,
    this.onCompareView,
    this.onEgoView,
    this.onScreenshot,
    this.onShare,
    this.onPinToCase,
  });

  final int uid;
  final VoidCallback? onBack;
  final ValueChanged<int>? onHopChange;
  final VoidCallback? onCommunityView;
  final VoidCallback? onTemporalView;
  final VoidCallback? onCompareView;
  final VoidCallback? onEgoView;
  final VoidCallback? onScreenshot;
  final VoidCallback? onShare;
  final VoidCallback? onPinToCase;

  @override
  State<GraphScreen> createState() => _GraphScreenState();
}

class _GraphScreenState extends State<GraphScreen> {
  int _hops = 2;
  GraphData? _graph;
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant GraphScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid) _load();
  }

  Future<void> _load() async {
    if (widget.uid <= 0) {
      setState(() => _error = 'No seed record — open a record from Search, then choose Graph');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await FbiRepository.graph(widget.uid, hops: _hops);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (result is RepoSuccess<GraphData>) {
        _graph = result.value;
      } else if (result is RepoFailure<GraphData>) {
        _error = result.message;
      } else {
        _error = 'DATA UNAVAILABLE — engine not initialised';
      }
    });
  }

  Widget _button(String label, VoidCallback onClick) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: TacticalButton(text: label, isPrimary: false, onClick: onClick),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TacticalHeader(
                title: 'RELATIONSHIP GRAPH',
                subtitle: 'Real edges from identity_links + family_relationships',
                onBack: widget.onBack,
                actions: const [
                  SvgIcon(name: AppIcons.network, size: 28),
                  SvgIcon(name: AppIcons.users, size: 28),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (var hop = 1; hop <= 3; hop++) ...[
                    TacticalButton(
                      text: '$hop hop${hop > 1 ? 's' : ''}',
                      enabled: hop != _hops,
                      onClick: () {
                        setState(() => _hops = hop);
                        widget.onHopChange?.call(hop);
                        _load();
                      },
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              Expanded(child: _buildBody()),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _button('Communities', () => widget.onCommunityView?.call()),
                    _button('Temporal', () => widget.onTemporalView?.call()),
                    _button('Compare', () => widget.onCompareView?.call()),
                    _button('Ego', () => widget.onEgoView?.call()),
                  ],
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _button('Screenshot', () => widget.onScreenshot?.call()),
                    _button('Share', () => widget.onShare?.call()),
                    _button('Pin to case', () => widget.onPinToCase?.call()),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return Center(
        child: TacticalLoadingIndicator(
          label: 'RESOLVING GRAPH...',
          gender: _graph?.nodes.isEmpty ?? true ? null : _graph!.nodes.first.gender,
        ),
      );
    }
    if (_error != null) {
      return SingleChildScrollView(
        child: Text(_error!, style: FbiText.bodyLarge.copyWith(color: FbiColors.alertCrimson)),
      );
    }
    final graph = _graph;
    if (graph == null) {
      return SingleChildScrollView(
        child: Text('Nothing to display.', style: FbiText.bodyMedium),
      );
    }
    if (graph.nodes.isEmpty) {
      return SingleChildScrollView(
        child: Text(
          'No confirmed relationships exist for this record in the connected shards.',
          style: FbiText.bodyMedium,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('${graph.nodes.length} nodes · ${graph.edges.length} real edges', style: FbiText.titleMedium),
        _genderLegend(),
        Expanded(
          child: ListView.builder(
            itemCount: graph.nodes.length + graph.edges.length,
            itemBuilder: (context, index) {
              if (index < graph.nodes.length) {
                return _nodeRow(graph.nodes[index]);
              }
              return _edgeRow(graph.edges[index - graph.nodes.length]);
            },
          ),
        ),
      ],
    );
  }

  Widget _genderLegend() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: const [
          TacticalAvatar(gender: 'F', size: 28),
          SizedBox(width: 6),
          Text('Female', style: TextStyle(fontSize: 11, color: FbiColors.accentCyan)),
          SizedBox(width: 16),
          TacticalAvatar(gender: 'M', size: 28),
          SizedBox(width: 6),
          Text('Male', style: TextStyle(fontSize: 11, color: FbiColors.infoBlue)),
          SizedBox(width: 16),
          TacticalAvatar(size: 28),
          SizedBox(width: 6),
          Text('Unknown', style: TextStyle(fontSize: 11, color: FbiColors.textMuted)),
        ],
      ),
    );
  }

  Widget _nodeRow(GraphNode node) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 3),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: FbiColors.surfacePrimary,
        borderRadius: FbiShapes.small,
        border: Border.all(color: FbiColors.surfaceHighlight),
      ),
      child: Row(
        children: [
          TacticalAvatar(gender: node.gender, size: 40),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  node.label.trim().isEmpty ? 'uid ${node.id}' : node.label,
                  style: FbiText.bodyLarge.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  'uid ${node.id} · hop ${node.level}',
                  style: FbiText.bodySmall.copyWith(color: FbiColors.textSecondary),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: FbiColors.surfaceElevated,
            ),
            child: Text('L${node.level}', style: FbiText.labelSmall.copyWith(color: FbiColors.accentCyan)),
          ),
        ],
      ),
    );
  }

  Widget _edgeRow(GraphEdge edge) {
    final relation = edge.relation.trim().isEmpty ? edge.type : edge.relation;
    final lower = relation.toLowerCase();
    final color = _femaleRelations.contains(lower) || edge.type.toLowerCase() == 'mother'
        ? FbiColors.accentCyan
        : _maleRelations.contains(lower) || edge.type.toLowerCase() == 'father'
            ? FbiColors.infoBlue
            : FbiColors.textSecondary;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          const SvgIcon(name: AppIcons.link, size: 16),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              '${edge.from} —[$relation]→ ${edge.to}',
              style: FbiText.labelSmall.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}
