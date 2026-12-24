/// Generic metadata for the 15 governance/quality tables (TABLE 14-28) from
/// database_schema.sql. The UI renders forms and lists from these specs.
library;

class FieldSpec {
  const FieldSpec(
    this.name,
    this.label, {
    this.required = false,
    this.numeric = false,
    this.decimal = false,
    this.multiline = false,
    this.options = const [],
  });

  final String name;
  final String label;
  final bool required;
  final bool numeric;
  final bool decimal;
  final bool multiline;
  final List<String> options;
}

class TableSpec {
  const TableSpec(
    this.key,
    this.title,
    this.subtitle,
    this.fields, {
    this.displayFields,
    this.readOnly = false,
    this.uniqueKey = false,
  });

  final String key;
  final String title;
  final String subtitle;
  final List<FieldSpec> fields;
  final List<String>? displayFields;
  final bool readOnly;
  final bool uniqueKey;

  List<String> get visibleFields =>
      displayFields ?? fields.take(3).map((f) => f.name).toList();
}

class GovRow {
  const GovRow({required this.table, required this.id, required this.values});

  final String table;
  final int id;
  final Map<String, String> values;

  GovRow copyWith({int? id, Map<String, String>? values}) => GovRow(
        table: table,
        id: id ?? this.id,
        values: values ?? this.values,
      );
}

const _types = ['telecom', 'gov', 'social', 'financial', 'manual'];
const _yesNo = ['0', '1'];
const _status = [
  'pending',
  'confirmed',
  'rejected',
  'active',
  'completed',
  'revoked',
  'ended',
  'disputed',
  'historical',
];

const List<TableSpec> governanceTableSpecs = [
  TableSpec('data_sources', 'DATA SOURCES', 'source registry (TABLE 14)', [
    FieldSpec('source_code', 'Source code *', required: true),
    FieldSpec('source_name', 'Source name *', required: true),
    FieldSpec('source_type', 'Type', options: _types),
    FieldSpec('trust_score', 'Trust score', decimal: true),
    FieldSpec('license_note', 'License note'),
    FieldSpec('last_sync_at', 'Last sync (DATETIME)'),
  ], uniqueKey: true),
  TableSpec('identity_links', 'IDENTITY LINKS', 'duplicate → canonical UID (TABLE 15)', [
    FieldSpec('canonical_uid', 'Canonical UID *', required: true, numeric: true),
    FieldSpec('duplicate_uid', 'Duplicate UID *', required: true, numeric: true),
    FieldSpec('match_method', 'Match method', options: ['aadhaar', 'mobile', 'pan', 'fuzzy']),
    FieldSpec('confidence', 'Confidence', decimal: true),
    FieldSpec('status', 'Status', options: _status),
  ]),
  TableSpec('aliases', 'ALIASES', 'naam ke variant (TABLE 16)', [
    FieldSpec('user_uid', 'User UID *', required: true, numeric: true),
    FieldSpec('alias_name', 'Alias name *', required: true),
    FieldSpec('alias_type', 'Alias type', options: ['nickname', 'transliteration', 'spelling', 'maiden', 'old_name']),
    FieldSpec('script', 'Script (Devanagari / Latin)'),
    FieldSpec('source_code', 'Source code'),
    FieldSpec('confidence', 'Confidence', decimal: true),
  ]),
  TableSpec('tags', 'TAGS', 'label taxonomy (TABLE 17)', [
    FieldSpec('tag_code', 'Tag code *', required: true),
    FieldSpec('label', 'Label *', required: true),
    FieldSpec('category', 'Category', options: ['risk', 'status', 'custom', 'source']),
    FieldSpec('color', 'Color (hex)'),
  ], uniqueKey: true),
  TableSpec('entity_tags', 'ENTITY TAGS', 'tag → person / case (TABLE 18)', [
    FieldSpec('tag_id', 'Tag ID *', required: true, numeric: true),
    FieldSpec('user_uid', 'User UID', numeric: true),
    FieldSpec('case_id', 'Case ID', numeric: true),
    FieldSpec('created_by', 'Created by'),
  ]),
  TableSpec('attachments', 'ATTACHMENTS', 'case evidence files (TABLE 19)', [
    FieldSpec('case_id', 'Case ID', numeric: true),
    FieldSpec('user_uid', 'User UID', numeric: true),
    FieldSpec('file_name', 'File name *', required: true),
    FieldSpec('file_type', 'File type', options: ['pdf', 'image', 'audio', 'doc']),
    FieldSpec('sha256_hash', 'SHA-256 hash'),
    FieldSpec('encrypted_path', 'Encrypted path *', required: true),
    FieldSpec('uploaded_by', 'Uploaded by'),
  ]),
  TableSpec('case_assignments', 'CASE ASSIGNMENTS', 'case → agent (TABLE 20)', [
    FieldSpec('case_id', 'Case ID *', required: true, numeric: true),
    FieldSpec('agent_id', 'Agent ID *', required: true),
    FieldSpec('role_in_case', 'Role', options: ['lead', 'member', 'reviewer']),
    FieldSpec('status', 'Status', options: _status),
  ]),
  TableSpec('alerts', 'ALERTS', 'tripwire / anomaly events (TABLE 21)', [
    FieldSpec('watchlist_id', 'Watchlist ID', numeric: true),
    FieldSpec('user_uid', 'User UID', numeric: true),
    FieldSpec('alert_type', 'Alert type *', required: true, options: ['watchlist_hit', 'geofence', 'proximity', 'anomaly']),
    FieldSpec('severity', 'Severity', options: ['low', 'medium', 'high', 'critical']),
    FieldSpec('message', 'Message'),
    FieldSpec('is_read', 'Read?', options: _yesNo),
  ]),
  TableSpec('consent_records', 'CONSENT RECORDS', 'DPDP / retention (TABLE 22)', [
    FieldSpec('user_uid', 'User UID *', required: true, numeric: true),
    FieldSpec('lawful_basis', 'Lawful basis'),
    FieldSpec('consent_given', 'Consent given?', options: _yesNo),
    FieldSpec('retention_days', 'Retention days', numeric: true),
    FieldSpec('deletion_requested', 'Deletion requested?', options: _yesNo),
  ]),
  TableSpec('schema_migrations', 'SCHEMA MIGRATIONS', 'version history (TABLE 23)', [
    FieldSpec('version', 'Version'),
    FieldSpec('description', 'Description'),
    FieldSpec('applied_at', 'Applied at'),
  ], readOnly: true),
  TableSpec('sync_state', 'SYNC STATE', 'Per-shard health (TABLE 24)', [
    FieldSpec('shard_id', 'Shard ID'),
    FieldSpec('shard_name', 'Shard file'),
    FieldSpec('status', 'Status'),
    FieldSpec('pending_edits', 'Pending edits'),
    FieldSpec('last_sync_at', 'Last sync'),
  ], readOnly: true),
  TableSpec('device_sessions', 'DEVICE SESSIONS', 'agent login (TABLE 25)', [
    FieldSpec('agent_id', 'Agent ID *', required: true),
    FieldSpec('device_id', 'Device ID'),
    FieldSpec('ip_address', 'IP address'),
    FieldSpec('expires_at', 'Expires at'),
    FieldSpec('revoked', 'Revoked?', options: _yesNo),
  ]),
  TableSpec('export_audit', 'EXPORT AUDIT', 'export accountability (TABLE 26)', [
    FieldSpec('agent_id', 'Agent ID *', required: true),
    FieldSpec('export_type', 'Export type', options: ['dossier', 'graph_image', 'case_board', 'csv']),
    FieldSpec('target_type', 'Target type', options: ['record', 'case', 'graph']),
    FieldSpec('target_id', 'Target ID'),
    FieldSpec('file_hash', 'File hash'),
    FieldSpec('record_count', 'Record count', numeric: true),
  ]),
  TableSpec('notes', 'NOTES', 'free-form agent notes (TABLE 27)', [
    FieldSpec('user_uid', 'User UID', numeric: true),
    FieldSpec('case_id', 'Case ID', numeric: true),
    FieldSpec('author', 'Author *', required: true),
    FieldSpec('note_text', 'Note text *', required: true, multiline: true),
    FieldSpec('pinned', 'Pinned?', options: _yesNo),
  ]),
  TableSpec('relation_validity', 'RELATION VALIDITY', 'time-based relations (TABLE 28)', [
    FieldSpec('relation_id', 'Relation ID *', required: true, numeric: true),
    FieldSpec('valid_from', 'Valid from (YYYY-MM-DD)'),
    FieldSpec('valid_to', 'Valid to (YYYY-MM-DD)'),
    FieldSpec('status', 'Status', options: _status),
    FieldSpec('evidence', 'Evidence'),
    FieldSpec('recorded_by', 'Recorded by'),
  ]),
];
