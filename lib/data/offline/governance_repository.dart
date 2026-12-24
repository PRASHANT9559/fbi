/// Generic repository for the 15 governance/quality tables.
library;

import 'package:sqflite/sqflite.dart';

import '../../models/governance.dart';

abstract class GovernanceRepository {
  List<TableSpec> tableSpecs();
  Future<List<GovRow>> rows(String table);

  /// Returns false when a required field is missing or the key already exists.
  Future<bool> insert(String table, Map<String, String> values);
  Future<bool> delete(String table, int id);
}

/// Seed rows mirrored from database_schema.sql.
final Map<String, List<Map<String, String>>> governanceSeedRows = {
  'data_sources': [
    {'source_code': 'uidai', 'source_name': 'UIDAI / Aadhaar', 'source_type': 'gov', 'trust_score': '0.99'},
    {'source_code': 'pan', 'source_name': 'PAN / Income Tax', 'source_type': 'gov', 'trust_score': '0.99'},
    {'source_code': 'voter', 'source_name': 'Election Commission', 'source_type': 'gov', 'trust_score': '0.95'},
    {'source_code': 'epfo', 'source_name': 'EPFO / UAN', 'source_type': 'gov', 'trust_score': '0.95'},
    {'source_code': 'telecom', 'source_name': 'Telecom Operator Data', 'source_type': 'telecom', 'trust_score': '0.80'},
    {'source_code': 'truecaller', 'source_name': 'Truecaller', 'source_type': 'social', 'trust_score': '0.60'},
    {'source_code': 'manual', 'source_name': 'Manual Field Entry', 'source_type': 'manual', 'trust_score': '0.70'},
  ],
  'tags': [
    {'tag_code': 'suspect', 'label': 'Suspect', 'category': 'risk', 'color': '#FF1744'},
    {'tag_code': 'informant', 'label': 'Informant', 'category': 'status', 'color': '#00E676'},
    {'tag_code': 'verified', 'label': 'Verified', 'category': 'status', 'color': '#29B6F6'},
    {'tag_code': 'priority', 'label': 'Priority', 'category': 'status', 'color': '#FFB300'},
    {'tag_code': 'custom', 'label': 'Custom', 'category': 'custom', 'color': '#42A5F5'},
  ],
  'schema_migrations': [
    {'version': '1', 'description': 'Core master + FTS + audit tables'},
    {'version': '2', 'description': 'relation_types + family_relationships'},
    {'version': '3', 'description': 'Data quality, governance and workflow tables'},
    {'version': '4', 'description': 'Privacy, evidence chain, RBAC, data quality, import, backup & online cache'},
  ],
  // sync_state rows come from the discovered shard files at runtime; never
  // seed a fixed shard count here.
  'sync_state': <Map<String, String>>[],
};

TableSpec? _specFor(String table) {
  for (final spec in governanceTableSpecs) {
    if (spec.key == table) return spec;
  }
  return null;
}

class InMemoryGovernanceRepository implements GovernanceRepository {
  InMemoryGovernanceRepository() {
    for (final entry in governanceSeedRows.entries) {
      _store[entry.key] = entry.value
          .map((row) => GovRow(table: entry.key, id: _nextId++, values: Map.of(row)))
          .toList();
    }
  }

  final Map<String, List<GovRow>> _store = {};
  int _nextId = 1;

  @override
  List<TableSpec> tableSpecs() => governanceTableSpecs;

  @override
  Future<List<GovRow>> rows(String table) async => List.of(_store[table] ?? const []);

  @override
  Future<bool> insert(String table, Map<String, String> values) async {
    final spec = _specFor(table);
    if (spec == null) return false;
    if (spec.fields.any((field) => field.required && (values[field.name] ?? '').trim().isEmpty)) {
      return false;
    }

    if (spec.uniqueKey) {
      final key = spec.fields.first.name;
      final keyValue = values[key];
      if (keyValue != null && keyValue.isNotEmpty) {
        final exists = (_store[table] ?? const []).any((row) => row.values[key] == keyValue);
        if (exists) return false;
      }
    }

    _store.putIfAbsent(table, () => []).add(
          GovRow(table: table, id: _nextId++, values: Map.of(values)),
        );
    return true;
  }

  @override
  Future<bool> delete(String table, int id) async {
    final list = _store[table];
    if (list == null) return false;
    final before = list.length;
    list.removeWhere((row) => row.id == id);
    return list.length != before;
  }
}

class SqliteGovernanceRepository implements GovernanceRepository {
  SqliteGovernanceRepository(this._db);

  final Database _db;

  @override
  List<TableSpec> tableSpecs() => governanceTableSpecs;

  @override
  Future<List<GovRow>> rows(String table) async {
    final spec = _specFor(table);
    if (spec == null) return const [];
    final rows = await _db.query(table, orderBy: 'id DESC');
    return rows.map((row) {
      final values = <String, String>{};
      for (final field in spec.fields) {
        values[field.name] = row[field.name]?.toString() ?? '';
      }
      return GovRow(
        table: table,
        id: row['id'] as int? ?? 0,
        values: values,
      );
    }).toList();
  }

  @override
  Future<bool> insert(String table, Map<String, String> values) async {
    final spec = _specFor(table);
    if (spec == null || spec.readOnly) return false;
    if (spec.fields.any((field) => field.required && (values[field.name] ?? '').trim().isEmpty)) {
      return false;
    }

    final row = <String, Object?>{};
    for (final field in spec.fields) {
      row[field.name] = values[field.name];
    }
    final id = await _db.insert(table, row);
    return id != -1;
  }

  @override
  Future<bool> delete(String table, int id) async {
    final count = await _db.delete(table, where: 'id = ?', whereArgs: [id]);
    return count > 0;
  }
}
