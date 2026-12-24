/// Crypto wallet UI backed by `crypto_profile` tables in
/// `database/schema/05_finance.sql`.
///
/// Empty by default. A wallet can be added manually with `source = manual`;
/// no transaction or alert is ever fabricated by the app.
library;

import 'package:flutter/material.dart';

import 'package:fbi_intel/data/offline/crypto_repository.dart';
import 'package:fbi_intel/data/offline/local_database.dart';
import 'package:fbi_intel/data/online/api_key_store.dart';
import 'package:fbi_intel/data/online/crypto_explorer_service.dart';
import 'package:fbi_intel/data/online/online_client.dart';
import 'package:fbi_intel/data/online/provider_catalog.dart';
import 'package:fbi_intel/models/crypto.dart';
import 'package:fbi_intel/models/online_intel.dart';
import 'package:fbi_intel/models/record.dart';
import 'package:fbi_intel/theme/fbi_theme.dart';
import 'package:fbi_intel/core/result.dart';

class CryptoScreen extends StatefulWidget {
  const CryptoScreen({
    super.key,
    this.onBack,
    this.repository,
  });

  final VoidCallback? onBack;
  final CryptoRepository? repository;

  @override
  State<CryptoScreen> createState() => _CryptoScreenState();
}

class _CryptoScreenState extends State<CryptoScreen> {
  late final CryptoRepository _repo;
  CryptoProfile _profile = const CryptoProfile();
  int _tab = 0; // 0 wallets | 1 transactions | 2 alerts | 3 exchanges
  int _walletFilter = 0;
  bool _loading = true;
  bool _adding = false;
  int? _syncingWalletId;
  bool _syncingAll = false;
  bool _onlineEnabled = false;
  bool _hasEtherscanKey = false;
  bool _hasTrongridKey = false;
  bool _autoSyncedInitial = false;
  final Map<int, CryptoChainSnapshot> _snapshots = {};
  Map<String, double> _inrRates = const {};
  String? _notice;

  static const List<String> _supportedChains = [
    'BTC',
    'ETH',
    'TRON',
    'USDT',
    'BNB',
    'MATIC',
  ];

  final TextEditingController _uid = TextEditingController();
  final TextEditingController _chain = TextEditingController(text: 'BTC');
  final TextEditingController _address = TextEditingController();
  final TextEditingController _exchange = TextEditingController();
  final TextEditingController _label = TextEditingController();

  @override
  void initState() {
    super.initState();
    _repo = widget.repository ?? LocalDatabase.crypto();
    _load();
  }

  @override
  void dispose() {
    for (final controller in [
      _uid, _chain, _address, _exchange, _label,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final profile = await _repo.load();
    final online = await OnlineModeService.instance.isEnabled();
    final etherscanProvider = providerById('etherscan');
    final trongridProvider = providerById('trongrid');
    final hasEthKey = etherscanProvider != null &&
        await ApiKeyStore.instance.has(etherscanProvider);
    final hasTrxKey = trongridProvider != null &&
        await ApiKeyStore.instance.has(trongridProvider);
    final rates = online
        ? await CryptoExplorerService.instance.fetchInrRates()
        : const <String, double>{};
    if (!mounted) return;
    setState(() {
      _profile = profile;
      _onlineEnabled = online;
      _hasEtherscanKey = hasEthKey;
      _hasTrongridKey = hasTrxKey;
      _inrRates = rates;
      _loading = false;
    });
    if (online && !_autoSyncedInitial) {
      _autoSyncedInitial = true;
      await _syncMissingBalances(profile.wallets);
    }
  }

  Future<void> _syncMissingBalances(List<CryptoWallet> wallets) async {
    final pending = wallets
        .where((w) => w.cachedBalance == null && !_snapshots.containsKey(w.walletId))
        .toList();
    if (pending.isEmpty) return;
    for (final wallet in pending) {
      if (!mounted) return;
      await _syncWallet(wallet, forceRefresh: false, quiet: true);
    }
  }

  Future<void> _syncAllWallets() async {
    if (_syncingAll || _syncingWalletId != null) return;
    if (!_onlineEnabled) {
      setState(() {
        _notice = 'Online enrichment is disabled — enable it in Settings to auto-fetch balances.';
      });
      return;
    }
    if (_profile.wallets.isEmpty) return;
    setState(() {
      _syncingAll = true;
      _notice = 'Refreshing balances for ${_profile.wallets.length} wallet(s)...';
    });
    var okCount = 0;
    for (final wallet in _profile.wallets) {
      if (!mounted) return;
      final ok = await _syncWallet(wallet, forceRefresh: true, quiet: true);
      if (ok) okCount++;
    }
    if (!mounted) return;
    setState(() {
      _syncingAll = false;
      _notice = 'Synced $okCount of ${_profile.wallets.length} wallet(s).';
    });
  }

  Future<bool> _syncWallet(
    CryptoWallet wallet, {
    bool forceRefresh = true,
    bool quiet = false,
  }) async {
    if (_syncingWalletId != null && _syncingWalletId != wallet.walletId) {
      return false;
    }
    setState(() {
      _syncingWalletId = wallet.walletId;
      if (!quiet) _notice = null;
    });
    final res = await CryptoExplorerService.instance.inspectWallet(
      chain: wallet.chain,
      address: wallet.address,
      walletId: wallet.walletId,
      forceRefresh: forceRefresh,
    );
    if (!mounted) return false;
    if (res is RepoSuccess<CryptoChainSnapshot>) {
      final snap = res.value;
      var savedCount = 0;
      for (final tx in snap.recentTransactions) {
        final id = await _repo.addTransaction(tx);
        if (id > 0) savedCount++;
      }
      final syncedAt = (snap.cachedAt ?? DateTime.now()).toIso8601String();
      await _repo.updateWalletSnapshot(
        wallet.walletId,
        balance: snap.balance,
        balanceInr: snap.balanceInr,
        txCount: snap.txCount,
        balanceSource: snap.source,
        lastSyncedAt: syncedAt,
      );
      if (!mounted) return true;
      setState(() {
        _snapshots[wallet.walletId] = snap;
        _syncingWalletId = null;
        if (!quiet) {
          _notice =
              'Live ${snap.chain} (${snap.source}): ${snap.balance.toStringAsFixed(6)} ${snap.unit}'
              '${snap.balanceInr != null ? ' (₹${snap.balanceInr!.toStringAsFixed(0)})' : ''} · '
              'imported $savedCount new tx(s)';
        }
      });
      await _load();
      return true;
    } else if (res is RepoFailure<CryptoChainSnapshot>) {
      setState(() {
        _syncingWalletId = null;
        if (!quiet) _notice = res.message;
      });
      return false;
    } else {
      setState(() {
        _syncingWalletId = null;
        if (!quiet) _notice = 'On-chain sync unavailable.';
      });
      return false;
    }
  }

  Future<void> _addWallet() async {
    final uid = int.tryParse(_uid.text.trim()) ?? 0;
    final rawChain = _chain.text.trim().toUpperCase();
    final chain = rawChain.isEmpty ? 'BTC' : rawChain;
    final address = _address.text.trim();
    if (uid <= 0 || address.isEmpty) {
      setState(() => _notice = 'user_uid and address are required.');
      return;
    }
    final id = await _repo.addWallet(CryptoWallet(
      userUid: uid,
      chain: chain,
      address: address,
      exchange: _exchange.text.trim(),
      label: _label.text.trim(),
      dataSource: 'manual',
    ));
    if (!mounted) return;
    if (id <= 0) {
      setState(() {
        _adding = false;
        _notice = 'Wallet already exists for this uid/chain/address';
      });
      await _load();
      return;
    }
    setState(() {
      _adding = false;
      _notice = _onlineEnabled
          ? 'Wallet saved — auto-fetching live $chain balance...'
          : 'Wallet added with source: manual (enable Online Enrichment in Settings to auto-fetch balance)';
      _uid.clear();
      _address.clear();
      _exchange.clear();
      _label.clear();
    });
    await _load();
    if (!_onlineEnabled || !mounted) return;

    CryptoWallet? created;
    for (final w in _profile.wallets) {
      if (w.walletId == id ||
          (w.userUid == uid && w.chain == chain && w.address == address)) {
        created = w;
        break;
      }
    }
    if (created != null) {
      await _syncWallet(created, forceRefresh: true);
    }
  }

  Future<void> _deleteWallet(CryptoWallet wallet) async {
    await _repo.deleteWallet(wallet.walletId);
    if (!mounted) return;
    setState(() {
      if (_walletFilter == wallet.walletId) _walletFilter = 0;
      _notice = 'Removed wallet ${_short(wallet.address)}';
    });
    await _load();
  }

  static String _short(String value) =>
      value.length <= 18 ? value : '${value.substring(0, 10)}…${value.substring(value.length - 6)}';

  Widget _tabChip(String label, int index) {
    return Expanded(
      child: TacticalChip(
        text: label,
        isSelected: _tab == index,
        onClick: () => setState(() => _tab = index),
      ),
    );
  }

  Widget _empty(String message) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: FbiText.bodyMedium.copyWith(color: FbiColors.textSecondary),
        ),
      );

  Color _riskColor(String flag) {
    switch (flag.toLowerCase()) {
      case 'sanctioned':
        return FbiColors.alertCrimson;
      case 'mixer':
        return FbiColors.accentAmber;
      case 'clean':
        return FbiColors.successGreen;
      default:
        return FbiColors.textMuted;
    }
  }

  Widget _walletCard(CryptoWallet wallet) {
    return TacticalCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _short(wallet.address),
                  style: FbiText.titleMedium.copyWith(fontFamily: 'monospace'),
                ),
              ),
              TacticalBadge(text: wallet.chain, color: FbiColors.accentCyan),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'uid ${wallet.userUid} · ${_profile.transactionCount(wallet.walletId)} tx · '
            'source: ${wallet.dataSource.isEmpty ? 'unknown' : wallet.dataSource}',
            style: FbiText.bodySmall.copyWith(color: FbiColors.textSecondary),
          ),
          if (wallet.label.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(wallet.label, style: FbiText.bodyMedium),
          ],
          if (wallet.exchange.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text('Exchange: ${wallet.exchange}', style: FbiText.bodySmall),
          ],
          if (_snapshots.containsKey(wallet.walletId) || wallet.cachedBalance != null) ...[
            const SizedBox(height: 6),
            Builder(
              builder: (context) {
                final snap = _snapshots[wallet.walletId];
                final bal = snap?.balance ?? wallet.cachedBalance!;
                final unit = snap?.unit ?? wallet.chain;
                final inr = snap?.balanceInr ?? wallet.cachedBalanceInr;
                final txTotal = snap?.txCount ??
                    wallet.cachedTxCount ??
                    _profile.transactionCount(wallet.walletId);
                final src = snap?.source ?? wallet.balanceSource ?? 'cached';
                return Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: FbiColors.surfaceHighlight.withValues(alpha: 0.45),
                    borderRadius: FbiShapes.small,
                    border: Border.all(
                      color: FbiColors.accentCyan.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Text(
                    'Balance ($src): ${bal.toStringAsFixed(6)} $unit'
                    '${inr != null ? ' · ₹${inr.toStringAsFixed(2)}' : ''}'
                    ' · $txTotal tx',
                    style: FbiText.bodySmall.copyWith(
                      color: FbiColors.accentCyan,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                );
              },
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              TacticalBadge(text: wallet.riskFlag, color: _riskColor(wallet.riskFlag)),
              const Spacer(),
              TextButton(
                onPressed: _syncingWalletId == wallet.walletId
                    ? null
                    : () => _syncWallet(wallet),
                child: Text(
                  _syncingWalletId == wallet.walletId ? 'Syncing...' : 'Sync On-Chain',
                  style: const TextStyle(color: Color(0xFF00E676)),
                ),
              ),
              TextButton(
                onPressed: () => setState(() {
                  _walletFilter = wallet.walletId;
                  _tab = 1;
                }),
                child: const Text('View txs', style: TextStyle(color: Color(0xFF80DEEA))),
              ),
              IconButton(
                onPressed: () => _deleteWallet(wallet),
                tooltip: 'Delete wallet',
                icon: const Icon(Icons.delete, color: FbiColors.alertCrimson, size: 18),
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                padding: EdgeInsets.zero,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _walletsView() {
    if (_profile.wallets.isEmpty) {
      return _empty(
        'No real crypto data connected. Add a wallet manually '
        '(source: manual) or wire a licensed chain/exchange feed.',
      );
    }
    return Column(
      children: [
        for (final wallet in _profile.wallets) ...[
          _walletCard(wallet),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  Widget _transactionsView() {
    final txs = _walletFilter == 0
        ? _profile.transactions
        : _profile.transactions.where((tx) => tx.walletId == _walletFilter).toList();
    return Column(
      children: [
        if (_walletFilter > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                const TacticalBadge(text: 'FILTERED WALLET', color: FbiColors.accentCyan),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () => setState(() => _walletFilter = 0),
                  child: const Text('Show all', style: TextStyle(color: Color(0xFF80DEEA))),
                ),
              ],
            ),
          ),
        if (txs.isEmpty)
          _empty('No real transactions for this wallet. Nothing is invented.')
        else
          for (final tx in txs) ...[
            TacticalCard(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _short(tx.txHash),
                    style: FbiText.labelLarge.copyWith(fontFamily: 'monospace'),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${tx.direction} · ${tx.asset} ${tx.amount}'
                    '${tx.valueInr > 0 ? ' (₹${tx.valueInr.toStringAsFixed(2)})' : ''}',
                    style: FbiText.bodyMedium,
                  ),
                  Text(
                    '${tx.transactedAt.isEmpty ? 'time unknown' : tx.transactedAt}'
                    ' · source: ${tx.source.isEmpty ? 'unknown' : tx.source}',
                    style: FbiText.bodySmall.copyWith(color: FbiColors.textSecondary),
                  ),
                  if (tx.isFlagged)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: TacticalBadge(
                        text: 'FLAGGED: ${tx.flagReason.isEmpty ? 'review' : tx.flagReason}',
                        color: FbiColors.alertCrimson,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
      ],
    );
  }

  Widget _alertsView() {
    if (_profile.alerts.isEmpty) {
      return _empty('No crypto alerts. Tables stay empty until a real feed reports something.');
    }
    return Column(
      children: [
        for (final alert in _profile.alerts) ...[
          TacticalCard(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(alert.alertType, style: FbiText.titleMedium),
                      Text(alert.detail, style: FbiText.bodySmall),
                      Text(
                        'source: ${alert.source.isEmpty ? 'unknown' : alert.source}',
                        style: FbiText.bodySmall.copyWith(color: FbiColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                TacticalBadge(
                  text: alert.severity,
                  color: alert.severity == 'critical'
                      ? FbiColors.alertCrimson
                      : alert.severity == 'high'
                          ? FbiColors.accentAmber
                          : FbiColors.infoBlue,
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  Widget _exchangesView() {
    if (_profile.exchanges.isEmpty) {
      return _empty('No exchange accounts linked. Nothing is invented.');
    }
    return Column(
      children: [
        for (final account in _profile.exchanges) ...[
          TacticalCard(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(account.exchangeName, style: FbiText.titleMedium),
                Text(
                  'uid ${account.userUid} · ${account.accountRefMasked}',
                  style: FbiText.bodySmall.copyWith(fontFamily: 'monospace'),
                ),
                Text(
                  'KYC: ${account.kycStatus} · source: ${account.dataSource.isEmpty ? 'unknown' : account.dataSource}',
                  style: FbiText.bodySmall.copyWith(color: FbiColors.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  Widget _addForm() {
    return TacticalCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('ADD WALLET (auto-fetch balance when online)', style: FbiText.titleMedium),
          const SizedBox(height: 10),
          TextField(
            controller: _uid,
            keyboardType: TextInputType.number,
            style: FbiText.bodyLarge,
            decoration: const InputDecoration(
              labelText: 'user_uid *',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final c in _supportedChains)
                TacticalChip(
                  text: c,
                  isSelected: _chain.text.trim().toUpperCase() == c,
                  onClick: () => setState(() => _chain.text = c),
                ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _chain,
            onChanged: (_) => setState(() {}),
            style: FbiText.bodyLarge,
            decoration: const InputDecoration(
              labelText: 'Chain (BTC / ETH / TRON / USDT / BNB / MATIC)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _address,
            style: FbiText.bodyLarge,
            decoration: const InputDecoration(
              labelText: 'Wallet address *',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _exchange,
            style: FbiText.bodyLarge,
            decoration: const InputDecoration(
              labelText: 'Exchange (optional)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _label,
            style: FbiText.bodyLarge,
            decoration: const InputDecoration(
              labelText: 'Label (optional)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TacticalButton(
                  text: 'SAVE & FETCH BALANCE',
                  onClick: _addWallet,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TacticalButton(
                  text: 'CANCEL',
                  isPrimary: false,
                  onClick: () => setState(() => _adding = false),
                ),
              ),
            ],
          ),
        ],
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
              title: 'CRYPTO WALLETS',
              subtitle: 'crypto_profile · SQLite + live BTC/ETH/TRON/USDT/EVM APIs',
              onBack: widget.onBack,
              actions: [
                TacticalBadge(
                  text: '${_profile.wallets.length} WALLETS',
                  color: FbiColors.accentCyan,
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: Text(
                'Auto-fetch: ${_onlineEnabled ? 'ON' : 'OFF (Settings)'} · '
                'Etherscan key: ${_hasEtherscanKey ? 'SAVED' : 'unset (ETH Blockscout fallback)'} · '
                'TronGrid key: ${_hasTrongridKey ? 'SAVED' : 'public quota'}',
                style: FbiText.bodySmall.copyWith(
                  color: _onlineEnabled ? FbiColors.accentCyan : FbiColors.textMuted,
                ),
              ),
            ),
            if (_inrRates.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  'Live INR (coingecko_api): '
                  '${_inrRates.entries.map((e) => '${e.key} ₹${e.value.toStringAsFixed(0)}').join(' · ')}',
                  style: FbiText.bodySmall.copyWith(color: FbiColors.successGreen),
                ),
              ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  _tabChip('Wallets', 0),
                  const SizedBox(width: 8),
                  _tabChip('Tx', 1),
                  const SizedBox(width: 8),
                  _tabChip('Alerts', 2),
                  const SizedBox(width: 8),
                  _tabChip('Exchanges', 3),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: TacticalButton(
                      text: 'ADD WALLET',
                      icon: Icons.add,
                      isPrimary: false,
                      expand: true,
                      onClick: () => setState(() => _adding = !_adding),
                    ),
                  ),
                  if (_profile.wallets.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: TacticalButton(
                        text: _syncingAll ? 'SYNCING...' : 'SYNC ALL',
                        icon: Icons.refresh,
                        isPrimary: true,
                        expand: true,
                        enabled: !_syncingAll && _syncingWalletId == null,
                        onClick: _syncAllWallets,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 8),
            if (_notice != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  _notice!,
                  style: FbiText.bodySmall.copyWith(color: FbiColors.successGreen),
                ),
              ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                child: _loading
                    ? const TacticalLoadingIndicator(label: 'LOADING CRYPTO PROFILE...')
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_adding) ...[
                            _addForm(),
                            const SizedBox(height: 12),
                          ],
                          if (_tab == 0)
                            _walletsView()
                          else if (_tab == 1)
                            _transactionsView()
                          else if (_tab == 2)
                            _alertsView()
                          else
                            _exchangesView(),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
