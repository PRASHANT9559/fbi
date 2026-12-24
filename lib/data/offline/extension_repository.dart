/// Repository for the 77 governance/body tables (`00`–`21` additions,
/// `22`–`27`, core audit and `29_body_profile.sql`).
///
/// Mirrors `GovernanceRepository`: backed by `fbi_local.db` via `sqflite`,
/// with an in-memory fallback when local storage is unavailable or under test.
library;

import 'package:sqflite/sqflite.dart';

import 'package:fbi_intel/models/governance.dart';
import 'package:fbi_intel/models/schema_extensions.dart';

abstract class ExtensionRepository {
  List<ExtensionDomain> domains();
  Future<List<GovRow>> rows(String table);
  Future<int> count(String table);
  Future<bool> insert(String table, Map<String, String> values);
  Future<bool> delete(String table, int id);
}

/// part_code, label_hi, label_en, region, parent_code — mirrors 29_body_profile.sql.
const List<List<String>> _bodyPartSeedData = [
  ['head', 'सिर', 'Head', 'head', ''],
  ['face', 'चेहरा', 'Face', 'head', 'head'],
  ['left_eye', 'बाँया आँख', 'Left eye', 'head', 'face'],
  ['right_eye', 'दाँया आँख', 'Right eye', 'head', 'face'],
  ['neck', 'गर्दन', 'Neck', 'neck', ''],
  ['chest', 'छाती', 'Chest', 'torso', ''],
  ['abdomen', 'पेट', 'Abdomen', 'torso', ''],
  ['back', 'पीठ', 'Back', 'torso', ''],
  ['left_arm', 'बाँया हाथ', 'Left arm', 'upper_limb', ''],
  ['right_arm', 'दाँया हाथ', 'Right arm', 'upper_limb', ''],
  ['left_hand', 'बाँया हथेली', 'Left hand', 'upper_limb', 'left_arm'],
  ['right_hand', 'दाँया हथेली', 'Right hand', 'upper_limb', 'right_arm'],
  ['left_leg', 'बाँया पैर', 'Left leg', 'lower_limb', ''],
  ['right_leg', 'दाँया पैर', 'Right leg', 'lower_limb', ''],
  ['left_foot', 'बाँया पैर (तलवा)', 'Left foot', 'lower_limb', 'left_leg'],
  ['right_foot', 'दाँया पैर (तलवा)', 'Right foot', 'lower_limb', 'right_leg'],
];

final Map<String, List<Map<String, String>>> extensionSeedRows = {
  'retention_policies': [
    {
      'policy_code': 'online_cache_default',
      'data_category': 'online_cache',
      'retention_days': '30',
      'auto_action': 'delete',
      'legal_basis': 'Operational freshness',
      'is_active': '1',
    },
    {
      'policy_code': 'geo_pins_standard',
      'data_category': 'geo',
      'retention_days': '365',
      'auto_action': 'review',
      'legal_basis': 'Lawful investigation retention',
      'is_active': '1',
    },
    {
      'policy_code': 'master_standard',
      'data_category': 'master_record',
      'retention_days': '1825',
      'auto_action': 'review',
      'legal_basis': 'Statutory case archive',
      'is_active': '1',
    },
  ],
  'processing_purposes': [
    {
      'purpose_code': 'lawful_inquiry',
      'title': 'Authorized Investigation',
      'lawful_basis': 'statutory_duty',
      'description': 'Case-linked identity & entity correlation',
      'active': '1',
    },
    {
      'purpose_code': 'data_quality',
      'title': 'Record Deduplication',
      'lawful_basis': 'legitimate_interest',
      'description': 'Maintaining accuracy across shards',
      'active': '1',
    },
  ],
  'role_permissions': [
    {'role_name': 'Admin', 'resource_name': 'master_records', 'action_name': 'read', 'allowed': '1'},
    {'role_name': 'Admin', 'resource_name': 'master_records', 'action_name': 'write', 'allowed': '1'},
    {'role_name': 'Admin', 'resource_name': 'master_records', 'action_name': 'export', 'allowed': '1'},
    {'role_name': 'Admin', 'resource_name': 'master_records', 'action_name': 'delete', 'allowed': '1'},
    {'role_name': 'Admin', 'resource_name': 'vault_timers', 'action_name': 'admin', 'allowed': '1'},
    {'role_name': 'Analyst', 'resource_name': 'master_records', 'action_name': 'read', 'allowed': '1'},
    {'role_name': 'Analyst', 'resource_name': 'master_records', 'action_name': 'write', 'allowed': '1'},
    {'role_name': 'Analyst', 'resource_name': 'master_records', 'action_name': 'export', 'allowed': '1'},
    {'role_name': 'Analyst', 'resource_name': 'cases', 'action_name': 'write', 'allowed': '1'},
    {'role_name': 'Viewer', 'resource_name': 'master_records', 'action_name': 'read', 'allowed': '1'},
    {'role_name': 'Viewer', 'resource_name': 'cases', 'action_name': 'read', 'allowed': '1'},
  ],
  'access_policies': [
    {
      'policy_code': 'pii_full_dossier',
      'resource_name': 'master_profile_360',
      'min_role': 'Analyst',
      'requires_mfa': '1',
      'requires_case_assignment': '0',
      'description': 'Full unmasked dossier access',
    },
    {
      'policy_code': 'pii_restricted',
      'resource_name': 'master_profile_restricted',
      'min_role': 'Viewer',
      'requires_mfa': '0',
      'requires_case_assignment': '0',
      'description': 'Minimum-field masked profile view',
    },
    {
      'policy_code': 'vault_wipe_ctrl',
      'resource_name': 'vault_timers',
      'min_role': 'Admin',
      'requires_mfa': '1',
      'requires_case_assignment': '0',
      'description': 'Confirm or disarm wipe timers',
    },
  ],
  'validation_rules': [
    {
      'rule_code': 'mobile_in_10',
      'field_name': 'primary_mobile',
      'rule_type': 'regex',
      'pattern_or_expr': r'^(?:\+91[\s-]?|91[\s-]?|0)?[6-9]\d{9}$',
      'severity': 'high',
      'description': 'Indian 10-digit mobile format',
      'active': '1',
    },
    {
      'rule_code': 'pan_format',
      'field_name': 'pan_number',
      'rule_type': 'regex',
      'pattern_or_expr': r'^[A-Za-z]{5}\d{4}[A-Za-z]$',
      'severity': 'high',
      'description': 'PAN 10-char format',
      'active': '1',
    },
    {
      'rule_code': 'pincode_in_6',
      'field_name': 'pincode',
      'rule_type': 'regex',
      'pattern_or_expr': r'^[1-9]\d{5}$',
      'severity': 'medium',
      'description': '6-digit Indian PIN code',
      'active': '1',
    },
    {
      'rule_code': 'ifsc_format',
      'field_name': 'ifsc_code',
      'rule_type': 'regex',
      'pattern_or_expr': r'^[A-Za-z]{4}0[A-Za-z0-9]{6}$',
      'severity': 'medium',
      'description': 'RBI 11-char IFSC format',
      'active': '1',
    },
  ],
  'field_classifications': [
    {'table_name': 'indian_user_master', 'field_name': 'aadhaar_id', 'sensitivity_level': 'restricted', 'mask_pattern': 'last4', 'notes': 'Unique national biometric ID'},
    {'table_name': 'indian_user_master', 'field_name': 'pan_number', 'sensitivity_level': 'restricted', 'mask_pattern': 'last4', 'notes': 'Taxpayer PAN identifier'},
    {'table_name': 'indian_user_master', 'field_name': 'passport_no', 'sensitivity_level': 'restricted', 'mask_pattern': 'last4', 'notes': 'Travel document identifier'},
    {'table_name': 'indian_user_master', 'field_name': 'driving_license_no', 'sensitivity_level': 'restricted', 'mask_pattern': 'last4', 'notes': 'Licence identifier'},
    {'table_name': 'indian_user_master', 'field_name': 'upi_handles', 'sensitivity_level': 'confidential', 'mask_pattern': 'mask', 'notes': 'Payment handle'},
    {'table_name': 'indian_user_master', 'field_name': 'primary_mobile', 'sensitivity_level': 'confidential', 'mask_pattern': 'last4', 'notes': 'Subscriber MSISDN'},
    {'table_name': 'indian_user_master', 'field_name': 'last_known_ip', 'sensitivity_level': 'confidential', 'mask_pattern': 'subnet', 'notes': 'Network IP address'},
    {'table_name': 'indian_user_master', 'field_name': 'full_name', 'sensitivity_level': 'internal', 'mask_pattern': 'none', 'notes': 'Subject display name'},
  ],
  'database_config_profiles': [
    {
      'profile_code': 'field_default',
      'journal_mode': 'WAL',
      'synchronous': 'NORMAL',
      'cache_kib': '-64000',
      'page_size': '65536',
      'foreign_keys': '1',
      'is_active': '1',
      'description': 'Offline field shard default',
    },
  ],
  'geo_data_sources': [
    {
      'source_code': 'postal_api',
      'display_name': 'India Post PINCODE API',
      'source_type': 'postal_api',
      'trust_score': '0.9',
      'license_note': 'Public postal service',
      'active': '1',
    },
    {
      'source_code': 'offline_dataset',
      'display_name': 'Bundled PINcode dataset',
      'source_type': 'offline_dataset',
      'trust_score': '0.7',
      'license_note': 'Offline reference data',
      'active': '1',
    },
    {
      'source_code': 'manual',
      'display_name': 'Operator verified',
      'source_type': 'manual',
      'trust_score': '0.8',
      'license_note': 'Documented field verification',
      'active': '1',
    },
  ],
  'body_part_catalog': [
    for (final part in _bodyPartSeedData)
      {
        'part_code': part[0],
        'label_hi': part[1],
        'label_en': part[2],
        'region': part[3],
        'parent_code': part[4],
      },
  ],
};

TableSpec? _specFor(String table) {
  for (final spec in allExtensionTableSpecs) {
    if (spec.key == table) return spec;
  }
  return null;
}

class InMemoryExtensionRepository implements ExtensionRepository {
  InMemoryExtensionRepository() {
    for (final entry in extensionSeedRows.entries) {
      _store[entry.key] = entry.value
          .map((row) => GovRow(table: entry.key, id: _nextId++, values: Map.of(row)))
          .toList();
    }
  }

  final Map<String, List<GovRow>> _store = {};
  int _nextId = 1;

  @override
  List<ExtensionDomain> domains() => extensionDomains;

  @override
  Future<List<GovRow>> rows(String table) async => List.of(_store[table] ?? const []);

  @override
  Future<int> count(String table) async => (_store[table] ?? const []).length;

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

class SqliteExtensionRepository implements ExtensionRepository {
  SqliteExtensionRepository(this._db);

  final Database _db;

  @override
  List<ExtensionDomain> domains() => extensionDomains;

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
  Future<int> count(String table) async {
    if (_specFor(table) == null) return 0;
    final rows = await _db.query(table, columns: ['COUNT(*) AS n']);
    return (rows.first['n'] as int?) ?? 0;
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
    final id = await _db.insert(
      table,
      row,
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    return id > 0;
  }

  @override
  Future<bool> delete(String table, int id) async {
    final count = await _db.delete(table, where: 'id = ?', whereArgs: [id]);
    return count > 0;
  }
}
