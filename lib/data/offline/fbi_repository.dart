/// Single gateway to the real Rust engine.
///
/// It never invents a value: every field is parsed from engine JSON. If the
/// engine is not initialised, or answers with `error`, the caller gets a
/// [RepoFailure] / [RepoNotReady] and the UI must show that state.
library;

import 'dart:convert';

import '../../core/config.dart';
import '../../models/record.dart';
import 'rust_bridge.dart';
import 'package:fbi_intel/core/result.dart';

class FbiRepository {
  FbiRepository._();

  /// Shard location is explicit configuration, never a guessed path.
  static Future<String?> shardPath() async {
    final config = await FbiConfig.tryLoad();
    return config?.ssdPath;
  }

  static Future<RepoResult<String>> configure(String shardPath) async {
    if (await RustBridge.instance.init(shardPath)) {
      return RepoSuccess(shardPath);
    }
    return RepoFailure(
      'Could not open the SQLite shards at $shardPath',
    );
  }

  static bool ready() => RustBridge.instance.isInitialized;

  static RepoResult<T> _parse<T>(
    String raw,
    T Function(Map<String, dynamic> object) transform,
  ) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return const RepoFailure('Invalid engine response');
      }
      if (decoded['available'] == false) {
        return RepoFailure(decoded['error']?.toString() ?? 'Unavailable');
      }
      if (decoded.containsKey('error')) {
        return RepoFailure(decoded['error'].toString());
      }
      return RepoSuccess(transform(decoded));
    } catch (error) {
      return RepoFailure('Invalid engine response: $error');
    }
  }

  static String _text(Map<String, dynamic> object, String key) {
    final value = object[key];
    return value == null ? '' : value.toString();
  }

  static int _int(Map<String, dynamic> object, String key) {
    final value = object[key];
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static Future<RepoResult<List<RecordSummary>>> search(
    String query, {
    int limit = 50,
  }) async {
    if (!ready()) return const RepoNotReady();
    final raw = await RustBridge.instance.search(query, limit: limit);
    return _parse(raw, (object) {
      final array = object['results'] as List<dynamic>? ?? const [];
      return array.map((entry) {
        final row = entry as Map<String, dynamic>;
        final gid = _int(row, 'gid');
        return RecordSummary(
          // The engine returns a collision-free global id
          // `(shard_no << 32) | user_uid`; fall back to the local uid only for
          // older native libraries that predate the gid field.
          uid: gid > 0 ? gid : _int(row, 'user_uid'),
          name: _text(row, 'full_name'),
          mobile: _text(row, 'primary_mobile'),
          city: _text(row, 'village_city'),
          state: _text(row, 'state'),
          pan: _text(row, 'pan_number'),
        );
      }).toList();
    });
  }

  static Future<RepoResult<RecordDetail>> record(int uid) async {
    if (!ready()) return const RepoNotReady();
    final raw = await RustBridge.instance.getRecord(uid);
    return _parse(raw, (object) {
      final fields = <String, String>{};
      object.forEach((key, value) {
        fields[key] = value == null ? '' : value.toString();
      });
      return RecordDetail(fields);
    });
  }

  static Future<RepoResult<int>> save(Map<String, dynamic> record) async {
    if (!ready()) return const RepoNotReady();
    final uid = await RustBridge.instance.saveRecord(jsonEncode(record));
    if (uid > 0) return RepoSuccess(uid);
    return const RepoFailure('The engine could not save this record');
  }

  static Future<RepoResult<int>> deleteRecord(int uid) async {
    if (!ready()) return const RepoNotReady();
    final gid = await RustBridge.instance.deleteRecord(uid);
    if (gid > 0) return RepoSuccess(gid);
    return const RepoFailure('The engine could not delete this record');
  }

  static Future<RepoResult<Map<String, dynamic>>> searchIndexStatus() async {
    if (!ready()) return const RepoNotReady();
    final raw = await RustBridge.instance.searchIndexStatus();
    return _parse(raw, (object) => object);
  }

  /// Incrementally builds/continues the rebuildable derived index. A short
  /// [maxMs] budget keeps the UI isolate free; call again until
  /// `shards_pending == 0 && shards_building == 0`.
  static Future<RepoResult<Map<String, dynamic>>> buildSearchIndex({
    int maxMs = 2000,
  }) async {
    if (!ready()) return const RepoNotReady();
    final raw = await RustBridge.instance.buildSearchIndex(maxMs: maxMs);
    return _parse(raw, (object) => object);
  }

  static Future<RepoResult<Map<String, dynamic>>> resetSearchIndex() async {
    if (!ready()) return const RepoNotReady();
    final raw = await RustBridge.instance.resetSearchIndex();
    return _parse(raw, (object) => object);
  }

  static Future<RepoResult<GraphData>> graph(int uid, {int hops = 2}) async {
    if (!ready()) return const RepoNotReady();
    final raw = await RustBridge.instance.getGraph(uid, maxHops: hops);
    return _parse(raw, (object) {
      final nodeArray = object['nodes'] as List<dynamic>? ?? const [];
      final edgeArray = object['edges'] as List<dynamic>? ?? const [];
      final nodes = nodeArray.map((entry) {
        final node = entry as Map<String, dynamic>;
        return GraphNode(
          id: _int(node, 'id'),
          label: _text(node, 'label'),
          level: _int(node, 'level'),
          gender: _text(node, 'gender'),
        );
      }).toList();
      final edges = edgeArray.map((entry) {
        final edge = entry as Map<String, dynamic>;
        return GraphEdge(
          from: _int(edge, 'from'),
          to: _int(edge, 'to'),
          type: _text(edge, 'link_type'),
          relation: _text(edge, 'relation_code'),
        );
      }).toList();
      return GraphData(nodes, edges);
    });
  }

  static Future<RepoResult<String>> communities() async {
    if (!ready()) return const RepoNotReady();
    final raw = await RustBridge.instance.detectCommunities();
    return _parse(
      raw,
      (object) => const JsonEncoder.withIndent('  ').convert(object),
    );
  }
}
