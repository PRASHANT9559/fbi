/// Domain models shared by the search, dossier and graph screens.
///
/// Every value here is parsed from the Rust engine response. Nothing is
/// invented: when the engine is unavailable the caller receives a failure or
/// not-ready result (see `core/result.dart`) and the UI must show that state.
library;

/// A single search hit returned by the shard FTS index.
class RecordSummary {
  const RecordSummary({
    required this.uid,
    required this.name,
    required this.mobile,
    required this.city,
    required this.state,
    required this.pan,
  });

  /// Global record id `(shard_no << 32) | user_uid` (or a legacy local uid
  /// when the native library is older). Use this for record, graph and save.
  final int uid;
  final String name;
  final String mobile;
  final String city;
  final String state;
  final String pan;
}

/// Full dossier. Only real columns from indian_user_master are shown.
class RecordDetail {
  const RecordDetail(this.fields);

  final Map<String, String> fields;

  String operator [](String key) => fields[key] ?? '';
}

class GraphNode {
  const GraphNode({
    required this.id,
    required this.label,
    required this.level,
    this.gender = '',
  });

  final int id;
  final String label;
  final int level;
  final String gender;
}

class GraphEdge {
  const GraphEdge({
    required this.from,
    required this.to,
    required this.type,
    this.relation = '',
  });

  final int from;
  final int to;
  final String type;
  final String relation;
}

class GraphData {
  const GraphData(this.nodes, this.edges);

  final List<GraphNode> nodes;
  final List<GraphEdge> edges;
}

