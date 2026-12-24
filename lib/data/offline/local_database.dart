/// Offline persistence for the family-relation and governance repositories.
///
/// Kotlin used Android's built-in SQLite API. Flutter uses `sqflite`, which is
/// async. When the database cannot be opened the app falls back to the
/// in-memory repositories, exactly like the Kotlin `LocalRepositories`.
library;

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../models/family.dart';
import '../../models/governance.dart';
import '../../models/schema_extensions.dart';
import 'crypto_repository.dart';
import 'extension_repository.dart';
import 'family_repository.dart';
import 'governance_repository.dart';

class LocalDatabase {
  LocalDatabase._();

  static Database? _database;
  static bool _initialised = false;

  static bool get isReady => _database != null;
  static Database? get db => _database;

  static Future<bool> init() async {
    if (_initialised) return _database != null;
    _initialised = true;
    try {
      final base = await getDatabasesPath();
      final database = await openDatabase(
        p.join(base, 'fbi_local.db'),
        version: 1,
        onConfigure: (db) async {
          await db.execute('PRAGMA busy_timeout = 5000');
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
          for (final ddl in _familyDdl) {
            await db.execute(ddl);
          }
          for (final ddl in _governanceDdl()) {
            await db.execute(ddl);
          }
          await _seedFamily(database: db);
          await _seedGovernance(database: db);
        },
      );
      _database = database;
      // A database that already existed still needs new tables + seeds.
      for (final ddl in _onlineDdl) {
        await database.execute(ddl);
      }
      // Older builds cached online lookups as plaintext. New rows use a keyed
      // lookup token, so legacy rows are unreachable; drop them instead of
      // leaving subject queries and payloads in SQLite in the clear.
      await database.delete(
        'online_enrichment_cache',
        where: "cache_key NOT LIKE 'v1:%'",
      );
      for (final ddl in _cryptoDdl) {
        await database.execute(ddl);
      }
      await _ensureColumns(database, 'crypto_wallets', {
        'cached_balance': 'REAL',
        'cached_balance_inr': 'REAL',
        'cached_tx_count': 'INTEGER',
        'balance_source': 'TEXT',
        'last_synced_at': 'TEXT',
      });
      await _ensureColumns(database, 'family_relationships', {
        'related_shard_id': 'INTEGER',
      });
      for (final ddl in _extensionDdl()) {
        await database.execute(ddl);
      }
      for (final ddl in _localFeatureDdl) {
        await database.execute(ddl);
      }
      await _seedFamily(database: database);
      await _seedGovernance(database: database);
      await _seedExtensions(database: database);
      return true;
    } catch (_) {
      _database = null;
      return false;
    }
  }

  static Future<void> dispose() async {
    await _database?.close();
    _database = null;
    _initialised = false;
  }

  static Future<void> _ensureColumns(
    Database db,
    String table,
    Map<String, String> columns,
  ) async {
    final rows = await db.rawQuery('PRAGMA table_info($table)');
    final existing = rows.map((row) => row['name']?.toString() ?? '').toSet();
    for (final entry in columns.entries) {
      if (!existing.contains(entry.key)) {
        await db.execute('ALTER TABLE $table ADD COLUMN ${entry.key} ${entry.value}');
      }
    }
  }

  /// Mirrors the crypto tables from database/schema/05_finance.sql.
  static const List<String> _cryptoDdl = [
    '''
    CREATE TABLE IF NOT EXISTS crypto_wallets (
      wallet_id INTEGER PRIMARY KEY AUTOINCREMENT,
      user_uid INTEGER NOT NULL,
      chain TEXT NOT NULL DEFAULT 'BTC'
        CHECK (chain IN ('BTC', 'ETH', 'TRON', 'USDT', 'SOL', 'MATIC', 'BNB', 'other')),
      address TEXT NOT NULL,
      exchange TEXT,
      label TEXT,
      risk_flag TEXT NOT NULL DEFAULT 'unknown'
        CHECK (risk_flag IN ('unknown', 'clean', 'sanctioned', 'mixer')),
      first_seen TEXT,
      last_seen TEXT,
      data_source TEXT,
      cached_balance REAL,
      cached_balance_inr REAL,
      cached_tx_count INTEGER,
      balance_source TEXT,
      last_synced_at TEXT,
      notes TEXT,
      UNIQUE(user_uid, chain, address)
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS crypto_transactions (
      txn_id INTEGER PRIMARY KEY AUTOINCREMENT,
      wallet_id INTEGER NOT NULL,
      tx_hash TEXT NOT NULL,
      from_address TEXT,
      to_address TEXT,
      asset TEXT DEFAULT 'BTC',
      chain TEXT NOT NULL DEFAULT 'BTC'
        CHECK (chain IN ('BTC', 'ETH', 'TRON', 'USDT', 'SOL', 'MATIC', 'BNB', 'other')),
      amount REAL NOT NULL DEFAULT 0 CHECK (amount >= 0),
      value_inr REAL DEFAULT 0 CHECK (value_inr IS NULL OR value_inr >= 0),
      transacted_at TEXT,
      direction TEXT NOT NULL DEFAULT 'incoming'
        CHECK (direction IN ('incoming', 'outgoing', 'swap')),
      source TEXT,
      source_hash TEXT,
      is_flagged INTEGER NOT NULL DEFAULT 0 CHECK (is_flagged IN (0, 1)),
      flag_reason TEXT,
      created_at TEXT,
      FOREIGN KEY(wallet_id) REFERENCES crypto_wallets(wallet_id) ON DELETE CASCADE,
      UNIQUE(chain, tx_hash)
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS crypto_exchange_accounts (
      exchange_account_id INTEGER PRIMARY KEY AUTOINCREMENT,
      user_uid INTEGER NOT NULL,
      exchange_name TEXT NOT NULL,
      account_ref_masked TEXT NOT NULL,
      kyc_status TEXT NOT NULL DEFAULT 'unknown'
        CHECK (kyc_status IN ('unknown', 'pending', 'verified', 'rejected')),
      linked_wallet_id INTEGER,
      data_source TEXT,
      first_seen TEXT,
      last_seen TEXT,
      FOREIGN KEY(linked_wallet_id) REFERENCES crypto_wallets(wallet_id) ON DELETE SET NULL,
      UNIQUE(user_uid, exchange_name, account_ref_masked)
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS crypto_alerts (
      alert_id INTEGER PRIMARY KEY AUTOINCREMENT,
      wallet_id INTEGER NOT NULL,
      alert_type TEXT NOT NULL,
      severity TEXT NOT NULL DEFAULT 'medium'
        CHECK (severity IN ('low', 'medium', 'high', 'critical')),
      detail TEXT,
      detected_at TEXT,
      source TEXT,
      is_read INTEGER NOT NULL DEFAULT 0 CHECK (is_read IN (0, 1)),
      action_taken TEXT,
      FOREIGN KEY(wallet_id) REFERENCES crypto_wallets(wallet_id) ON DELETE CASCADE
    )
    ''',
    'CREATE INDEX IF NOT EXISTS idx_crypto_wallet_user ON crypto_wallets(user_uid)',
    'CREATE INDEX IF NOT EXISTS idx_crypto_wallet_addr ON crypto_wallets(address)',
    'CREATE INDEX IF NOT EXISTS idx_crypto_wallet_chain ON crypto_wallets(chain)',
    'CREATE INDEX IF NOT EXISTS idx_crypto_wallet_risk ON crypto_wallets(risk_flag)',
    'CREATE INDEX IF NOT EXISTS idx_crypto_txn_wallet ON crypto_transactions(wallet_id)',
    'CREATE INDEX IF NOT EXISTS idx_crypto_txn_hash ON crypto_transactions(tx_hash)',
    'CREATE INDEX IF NOT EXISTS idx_crypto_txn_from ON crypto_transactions(from_address)',
    'CREATE INDEX IF NOT EXISTS idx_crypto_txn_to ON crypto_transactions(to_address)',
    'CREATE INDEX IF NOT EXISTS idx_crypto_txn_time ON crypto_transactions(transacted_at)',
    'CREATE INDEX IF NOT EXISTS idx_crypto_txn_flag ON crypto_transactions(is_flagged)',
    'CREATE INDEX IF NOT EXISTS idx_crypto_exchange_user ON crypto_exchange_accounts(user_uid)',
    'CREATE INDEX IF NOT EXISTS idx_crypto_exchange_wallet ON crypto_exchange_accounts(linked_wallet_id)',
    'CREATE INDEX IF NOT EXISTS idx_crypto_alert_wallet ON crypto_alerts(wallet_id)',
    'CREATE INDEX IF NOT EXISTS idx_crypto_alert_severity ON crypto_alerts(severity)',
  ];

  /// Cache for opt-in online enrichment. Mirrors 20_map_geo.sql + 28_online_cache.sql.
  static const List<String> _onlineDdl = [
    '''
    CREATE TABLE IF NOT EXISTS pincode_cache (
      pincode TEXT PRIMARY KEY CHECK (pincode GLOB '[1-9][0-9][0-9][0-9][0-9][0-9]'),
      district TEXT,
      state TEXT,
      country TEXT DEFAULT 'India',
      latitude REAL CHECK (latitude IS NULL OR (latitude >= -90.0 AND latitude <= 90.0)),
      longitude REAL CHECK (longitude IS NULL OR (longitude >= -180.0 AND longitude <= 180.0)),
      source TEXT DEFAULT 'postal_api',
      cached_at TEXT,
      expires_at TEXT
    )
    ''',
    'CREATE INDEX IF NOT EXISTS idx_pincode_state ON pincode_cache(state)',
    'CREATE INDEX IF NOT EXISTS idx_pincode_expiry ON pincode_cache(expires_at)',
    '''
    CREATE TABLE IF NOT EXISTS online_enrichment_cache (
      cache_key TEXT PRIMARY KEY,
      provider_id TEXT NOT NULL,
      query_value TEXT NOT NULL,
      payload_json TEXT NOT NULL CHECK (json_valid(payload_json)),
      source TEXT NOT NULL,
      status_code INTEGER,
      hit_count INTEGER NOT NULL DEFAULT 0 CHECK (hit_count >= 0),
      cached_at TEXT,
      last_accessed_at TEXT,
      expires_at TEXT
    )
    ''',
    'CREATE INDEX IF NOT EXISTS idx_online_cache_provider ON online_enrichment_cache(provider_id)',
    'CREATE INDEX IF NOT EXISTS idx_online_cache_expiry ON online_enrichment_cache(expires_at)',
    'CREATE INDEX IF NOT EXISTS idx_online_cache_lookup ON online_enrichment_cache(provider_id, query_value, expires_at)',
  ];

  /// Camera/voice/PDF drafts and record photo attachments. Values are written
  /// by [DraftStore] and [AttachmentStore]; the cipher text never leaves the
  /// device and the AES key lives in the platform keystore.
  static const List<String> _localFeatureDdl = [
    '''
    CREATE TABLE IF NOT EXISTS encrypted_drafts (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      kind TEXT NOT NULL,
      title TEXT NOT NULL,
      cipher_json TEXT NOT NULL,
      created_at TEXT,
      updated_at TEXT
    )
    ''',
    'CREATE INDEX IF NOT EXISTS idx_drafts_kind ON encrypted_drafts(kind)',
    '''
    CREATE TABLE IF NOT EXISTS record_attachments (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      user_uid INTEGER NOT NULL,
      file_path TEXT NOT NULL,
      sha256 TEXT NOT NULL,
      mime TEXT,
      size_bytes INTEGER,
      source TEXT,
      created_at TEXT
    )
    ''',
    'CREATE INDEX IF NOT EXISTS idx_attach_user ON record_attachments(user_uid)',
    'CREATE INDEX IF NOT EXISTS idx_attach_hash ON record_attachments(sha256)',
  ];

  static const List<String> _familyDdl = [
    '''
    CREATE TABLE IF NOT EXISTS relation_types (
      relation_code TEXT PRIMARY KEY,
      label_hi TEXT,
      label_en TEXT,
      category TEXT DEFAULT 'blood'
        CHECK (category IN ('blood', 'in-law', 'step', 'social', 'other')),
      reciprocal_code TEXT,
      is_custom INTEGER DEFAULT 0 CHECK (is_custom IN (0, 1))
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS family_relationships (
      relation_id INTEGER PRIMARY KEY AUTOINCREMENT,
      user_uid INTEGER NOT NULL,
      related_user_uid INTEGER,
      related_shard_id INTEGER,
      relation_code TEXT NOT NULL DEFAULT 'other',
      custom_label TEXT,
      relative_name TEXT,
      relative_mobile TEXT,
      notes TEXT,
      data_source TEXT,
      created_at TEXT DEFAULT CURRENT_TIMESTAMP,
      created_by TEXT,
      FOREIGN KEY(relation_code) REFERENCES relation_types(relation_code) ON UPDATE CASCADE,
      CHECK (related_user_uid IS NOT NULL OR relative_name IS NOT NULL),
      CHECK (related_user_uid IS NULL OR related_shard_id IS NOT NULL OR related_user_uid <> user_uid),
      CHECK (relation_code <> 'other' OR (custom_label IS NOT NULL AND TRIM(custom_label) <> ''))
    )
    ''',
    'CREATE INDEX IF NOT EXISTS idx_local_rel_user ON family_relationships(user_uid)',
    'CREATE INDEX IF NOT EXISTS idx_local_rel_related ON family_relationships(related_user_uid)',
    'CREATE INDEX IF NOT EXISTS idx_local_rel_code ON family_relationships(relation_code)',
  ];

  static List<String> _governanceDdl() {
    return governanceTableSpecs.map((spec) {
      final columns = spec.fields
          .map((field) => '${field.name} TEXT')
          .join(', ');
      final unique =
          const {
            'data_sources',
            'tags',
            'schema_migrations',
            'sync_state',
          }.contains(spec.key)
          ? ', UNIQUE(${spec.fields.first.name})'
          : '';
      return 'CREATE TABLE IF NOT EXISTS ${spec.key} '
          '(id INTEGER PRIMARY KEY AUTOINCREMENT, $columns$unique)';
    }).toList();
  }

  static Future<void> _seedFamily({required Database database}) async {
    for (final type in relationTypeSeeds) {
      await database.insert('relation_types', {
        'relation_code': type.code,
        'label_hi': type.labelHi,
        'label_en': type.labelEn,
        'category': type.category,
        'reciprocal_code': type.reciprocalCode,
        'is_custom': type.isCustom ? 1 : 0,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
  }

  static Future<void> _seedGovernance({required Database database}) async {
    for (final table in const [
      'data_sources',
      'tags',
      'schema_migrations',
      'sync_state',
    ]) {
      for (final row
          in governanceSeedRows[table] ?? const <Map<String, String>>[]) {
        await database.insert(
          table,
          row,
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    }
  }

  static List<String> _extensionDdl() {
    return allExtensionTableSpecs.map((spec) {
      final columns = spec.fields
          .map((field) => '${field.name} TEXT')
          .join(', ');
      final unique = spec.uniqueKey
          ? ', UNIQUE(${spec.fields.first.name})'
          : '';
      return 'CREATE TABLE IF NOT EXISTS ${spec.key} '
          '(id INTEGER PRIMARY KEY AUTOINCREMENT, $columns$unique)';
    }).toList();
  }

  static Future<void> _seedExtensions({required Database database}) async {
    for (final entry in extensionSeedRows.entries) {
      final countRow = await database.query(
        entry.key,
        columns: ['COUNT(*) AS n'],
      );
      final existing = (countRow.first['n'] as int?) ?? 0;
      if (existing > 0) continue;
      for (final row in entry.value) {
        await database.insert(
          entry.key,
          row,
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    }
  }

  static FamilyRelationshipRepository family() {
    final database = _database;
    return database == null
        ? InMemoryFamilyRelationshipRepository()
        : SqliteFamilyRelationshipRepository(database);
  }

  static GovernanceRepository governance() {
    final database = _database;
    return database == null
        ? InMemoryGovernanceRepository()
        : SqliteGovernanceRepository(database);
  }

  static CryptoRepository crypto() {
    final database = _database;
    return database == null
        ? InMemoryCryptoRepository()
        : SqliteCryptoRepository(database);
  }

  static ExtensionRepository extensions() {
    final database = _database;
    return database == null
        ? InMemoryExtensionRepository()
        : SqliteExtensionRepository(database);
  }
}
