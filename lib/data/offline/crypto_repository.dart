/// Repository for the crypto layer. Empty by default — no wallet or
/// transaction is ever invented by the app.
library;

import 'package:sqflite/sqflite.dart';

import '../../models/crypto.dart';

abstract class CryptoRepository {
  Future<CryptoProfile> load();
  Future<int> addWallet(CryptoWallet wallet);
  Future<int> addTransaction(CryptoTransaction transaction);
  Future<bool> updateWalletSnapshot(
    int walletId, {
    double? balance,
    double? balanceInr,
    int? txCount,
    String? balanceSource,
    String? lastSyncedAt,
  });
  Future<bool> deleteWallet(int walletId);
}

class InMemoryCryptoRepository implements CryptoRepository {
  final List<CryptoWallet> _wallets = [];
  final List<CryptoTransaction> _transactions = [];
  final List<CryptoExchangeAccount> _exchanges = [];
  final List<CryptoAlert> _alerts = [];
  int _nextWalletId = 1;
  int _nextTxnId = 1;

  @override
  Future<CryptoProfile> load() async => CryptoProfile(
        wallets: List.of(_wallets),
        transactions: List.of(_transactions),
        exchanges: List.of(_exchanges),
        alerts: List.of(_alerts),
      );

  @override
  Future<int> addWallet(CryptoWallet wallet) async {
    final id = _nextWalletId++;
    _wallets.add(CryptoWallet(
      walletId: id,
      userUid: wallet.userUid,
      chain: wallet.chain,
      address: wallet.address,
      exchange: wallet.exchange,
      label: wallet.label,
      riskFlag: wallet.riskFlag,
      dataSource: wallet.dataSource,
      firstSeen: wallet.firstSeen.isEmpty
          ? DateTime.now().toIso8601String()
          : wallet.firstSeen,
      lastSeen: wallet.lastSeen,
      cachedBalance: wallet.cachedBalance,
      cachedBalanceInr: wallet.cachedBalanceInr,
      cachedTxCount: wallet.cachedTxCount,
      balanceSource: wallet.balanceSource,
      lastSyncedAt: wallet.lastSyncedAt,
    ));
    return id;
  }

  @override
  Future<bool> updateWalletSnapshot(
    int walletId, {
    double? balance,
    double? balanceInr,
    int? txCount,
    String? balanceSource,
    String? lastSyncedAt,
  }) async {
    final index = _wallets.indexWhere((item) => item.walletId == walletId);
    if (index < 0) return false;
    final current = _wallets[index];
    final syncedAt = lastSyncedAt ?? DateTime.now().toIso8601String();
    _wallets[index] = CryptoWallet(
      walletId: current.walletId,
      userUid: current.userUid,
      chain: current.chain,
      address: current.address,
      exchange: current.exchange,
      label: current.label,
      riskFlag: current.riskFlag,
      dataSource: current.dataSource,
      firstSeen: current.firstSeen,
      lastSeen: syncedAt,
      cachedBalance: balance ?? current.cachedBalance,
      cachedBalanceInr: balanceInr ?? current.cachedBalanceInr,
      cachedTxCount: txCount ?? current.cachedTxCount,
      balanceSource: balanceSource ?? current.balanceSource,
      lastSyncedAt: syncedAt,
    );
    return true;
  }

  @override
  Future<int> addTransaction(CryptoTransaction transaction) async {
    final id = _nextTxnId++;
    _transactions.add(CryptoTransaction(
      txnId: id,
      walletId: transaction.walletId,
      txHash: transaction.txHash,
      fromAddress: transaction.fromAddress,
      toAddress: transaction.toAddress,
      asset: transaction.asset,
      chain: transaction.chain,
      amount: transaction.amount,
      valueInr: transaction.valueInr,
      transactedAt: transaction.transactedAt,
      direction: transaction.direction,
      source: transaction.source,
      isFlagged: transaction.isFlagged,
      flagReason: transaction.flagReason,
    ));
    return id;
  }

  @override
  Future<bool> deleteWallet(int walletId) async {
    final before = _wallets.length;
    _wallets.removeWhere((item) => item.walletId == walletId);
    _transactions.removeWhere((item) => item.walletId == walletId);
    _alerts.removeWhere((item) => item.walletId == walletId);
    _exchanges.removeWhere((item) => item.linkedWalletId == walletId);
    return _wallets.length != before;
  }
}

class SqliteCryptoRepository implements CryptoRepository {
  SqliteCryptoRepository(this._db);

  final Database _db;

  static String _txt(Map<String, Object?> row, String key) =>
      row[key]?.toString() ?? '';
  static int _int(Map<String, Object?> row, String key) =>
      row[key] is int ? row[key] as int : int.tryParse(_txt(row, key)) ?? 0;
  static double _dbl(Map<String, Object?> row, String key) =>
      row[key] is num ? (row[key] as num).toDouble() : double.tryParse(_txt(row, key)) ?? 0;
  static bool _bool(Map<String, Object?> row, String key) =>
      (row[key] is int ? row[key] as int : int.tryParse(_txt(row, key)) ?? 0) == 1;

  static double? _nullableDbl(Map<String, Object?> row, String key) {
    final raw = row[key];
    if (raw == null) return null;
    if (raw is num) return raw.toDouble();
    return double.tryParse(raw.toString());
  }

  static int? _nullableInt(Map<String, Object?> row, String key) {
    final raw = row[key];
    if (raw == null) return null;
    if (raw is int) return raw;
    return int.tryParse(raw.toString());
  }

  static String? _nullableTxt(Map<String, Object?> row, String key) {
    final raw = row[key]?.toString().trim() ?? '';
    return raw.isEmpty ? null : raw;
  }

  @override
  Future<CryptoProfile> load() async {
    final walletRows = await _db.query('crypto_wallets', orderBy: 'wallet_id DESC');
    final txRows = await _db.query('crypto_transactions', orderBy: 'txn_id DESC');
    final exchangeRows =
        await _db.query('crypto_exchange_accounts', orderBy: 'exchange_account_id DESC');
    final alertRows = await _db.query('crypto_alerts', orderBy: 'alert_id DESC');

    return CryptoProfile(
      wallets: walletRows.map((row) {
        return CryptoWallet(
          walletId: _int(row, 'wallet_id'),
          userUid: _int(row, 'user_uid'),
          chain: _txt(row, 'chain'),
          address: _txt(row, 'address'),
          exchange: _txt(row, 'exchange'),
          label: _txt(row, 'label'),
          riskFlag: _txt(row, 'risk_flag').isEmpty ? 'unknown' : _txt(row, 'risk_flag'),
          dataSource: _txt(row, 'data_source'),
          firstSeen: _txt(row, 'first_seen'),
          lastSeen: _txt(row, 'last_seen'),
          cachedBalance: _nullableDbl(row, 'cached_balance'),
          cachedBalanceInr: _nullableDbl(row, 'cached_balance_inr'),
          cachedTxCount: _nullableInt(row, 'cached_tx_count'),
          balanceSource: _nullableTxt(row, 'balance_source'),
          lastSyncedAt: _nullableTxt(row, 'last_synced_at'),
        );
      }).toList(),
      transactions: txRows.map((row) {
        return CryptoTransaction(
          txnId: _int(row, 'txn_id'),
          walletId: _int(row, 'wallet_id'),
          txHash: _txt(row, 'tx_hash'),
          fromAddress: _txt(row, 'from_address'),
          toAddress: _txt(row, 'to_address'),
          asset: _txt(row, 'asset'),
          chain: _txt(row, 'chain'),
          amount: _dbl(row, 'amount'),
          valueInr: _dbl(row, 'value_inr'),
          transactedAt: _txt(row, 'transacted_at'),
          direction: _txt(row, 'direction'),
          source: _txt(row, 'source'),
          isFlagged: _bool(row, 'is_flagged'),
          flagReason: _txt(row, 'flag_reason'),
        );
      }).toList(),
      exchanges: exchangeRows.map((row) {
        return CryptoExchangeAccount(
          exchangeAccountId: _int(row, 'exchange_account_id'),
          userUid: _int(row, 'user_uid'),
          exchangeName: _txt(row, 'exchange_name'),
          accountRefMasked: _txt(row, 'account_ref_masked'),
          kycStatus: _txt(row, 'kyc_status').isEmpty ? 'unknown' : _txt(row, 'kyc_status'),
          linkedWalletId: _int(row, 'linked_wallet_id'),
          dataSource: _txt(row, 'data_source'),
        );
      }).toList(),
      alerts: alertRows.map((row) {
        return CryptoAlert(
          alertId: _int(row, 'alert_id'),
          walletId: _int(row, 'wallet_id'),
          alertType: _txt(row, 'alert_type'),
          severity: _txt(row, 'severity').isEmpty ? 'medium' : _txt(row, 'severity'),
          detail: _txt(row, 'detail'),
          detectedAt: _txt(row, 'detected_at'),
          source: _txt(row, 'source'),
          isRead: _bool(row, 'is_read'),
        );
      }).toList(),
    );
  }

  @override
  Future<int> addWallet(CryptoWallet wallet) {
    return _db.insert(
      'crypto_wallets',
      {
        'user_uid': wallet.userUid,
        'chain': wallet.chain,
        'address': wallet.address,
        'exchange': wallet.exchange,
        'label': wallet.label,
        'risk_flag': wallet.riskFlag,
        'data_source': wallet.dataSource,
        'first_seen': wallet.firstSeen.isEmpty
            ? DateTime.now().toIso8601String()
            : wallet.firstSeen,
        'last_seen': wallet.lastSeen,
        'cached_balance': wallet.cachedBalance,
        'cached_balance_inr': wallet.cachedBalanceInr,
        'cached_tx_count': wallet.cachedTxCount,
        'balance_source': wallet.balanceSource,
        'last_synced_at': wallet.lastSyncedAt,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  @override
  Future<bool> updateWalletSnapshot(
    int walletId, {
    double? balance,
    double? balanceInr,
    int? txCount,
    String? balanceSource,
    String? lastSyncedAt,
  }) async {
    final syncedAt = lastSyncedAt ?? DateTime.now().toIso8601String();
    final updates = <String, Object?>{
      'last_seen': syncedAt,
      'last_synced_at': syncedAt,
    };
    if (balance != null) updates['cached_balance'] = balance;
    if (balanceInr != null) updates['cached_balance_inr'] = balanceInr;
    if (txCount != null) updates['cached_tx_count'] = txCount;
    if (balanceSource != null && balanceSource.trim().isNotEmpty) {
      updates['balance_source'] = balanceSource.trim();
    }
    final count = await _db.update(
      'crypto_wallets',
      updates,
      where: 'wallet_id = ?',
      whereArgs: [walletId],
    );
    return count > 0;
  }

  @override
  Future<int> addTransaction(CryptoTransaction transaction) {
    return _db.insert(
      'crypto_transactions',
      {
        'wallet_id': transaction.walletId,
        'tx_hash': transaction.txHash,
        'from_address': transaction.fromAddress,
        'to_address': transaction.toAddress,
        'asset': transaction.asset,
        'chain': transaction.chain,
        'amount': transaction.amount,
        'value_inr': transaction.valueInr,
        'transacted_at': transaction.transactedAt,
        'direction': transaction.direction,
        'source': transaction.source,
        'is_flagged': transaction.isFlagged ? 1 : 0,
        'flag_reason': transaction.flagReason,
        'created_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  @override
  Future<bool> deleteWallet(int walletId) async {
    await _db.delete('crypto_transactions', where: 'wallet_id = ?', whereArgs: [walletId]);
    await _db.delete('crypto_alerts', where: 'wallet_id = ?', whereArgs: [walletId]);
    await _db.update(
      'crypto_exchange_accounts',
      {'linked_wallet_id': null},
      where: 'linked_wallet_id = ?',
      whereArgs: [walletId],
    );
    final count = await _db.delete(
      'crypto_wallets',
      where: 'wallet_id = ?',
      whereArgs: [walletId],
    );
    return count > 0;
  }
}
