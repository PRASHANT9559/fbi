/// Opt-in blockchain explorer & INR spot valuation:
/// - Bitcoin (BTC): Blockstream Esplora REST API (zero key)
/// - Ethereum (ETH / USDT-ERC20): Etherscan v2 (when `etherscan_api_key` saved) or Blockscout v2 (zero key)
/// - BNB / MATIC: Etherscan v2 (`etherscan_api_key` required)
/// - TRON / USDT-TRC20: TronGrid REST API (public or keyed via `trongrid_api_key`)
/// - INR spot rates: CoinGecko simple price API
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:fbi_intel/data/online/api_key_store.dart';
import 'package:fbi_intel/data/online/online_client.dart';
import 'package:fbi_intel/data/online/provider_catalog.dart';
import 'package:fbi_intel/models/crypto.dart';
import 'package:fbi_intel/models/online_intel.dart';
import 'package:fbi_intel/models/record.dart';
import 'package:fbi_intel/core/result.dart';

class CryptoExplorerService {
  CryptoExplorerService({
    OnlineHttpClient? client,
    OnlineModeService? mode,
    ApiKeyStore? keyStore,
  })  : _client = client ?? DefaultOnlineHttpClient(),
        _mode = mode ?? OnlineModeService.instance,
        _keyStore = keyStore ?? ApiKeyStore.instance;

  static final CryptoExplorerService instance = CryptoExplorerService();

  static const Duration rateTtl = Duration(minutes: 15);
  static const Duration snapshotTtl = Duration(minutes: 10);
  static const String usdtTrc20Contract = 'TR7NHqjeKQxGTCi8q8ZY4pL8otSzgjLj6t';
  static const String usdtErc20Contract = '0xdac17f958d2ee523a2206206994597c13d831ec7';

  static final RegExp btcAddressPattern = RegExp(
    r'^(?:[13][a-km-zA-HJ-NP-Z1-9]{25,34}|bc1[ac-hj-np-z02-9]{11,71})$',
  );
  static final RegExp ethAddressPattern = RegExp(r'^0x[a-fA-F0-9]{40}$');
  static final RegExp tronAddressPattern = RegExp(r'^T[1-9A-HJ-NP-Za-km-z]{33}$');

  final OnlineHttpClient _client;
  final OnlineModeService _mode;
  final ApiKeyStore _keyStore;

  static String _walletCacheKey(String chain, String address) =>
      'crypto_wallet:${chain.toLowerCase()}:${address.toLowerCase()}';

  Future<Map<String, double>> fetchInrRates({bool forceRefresh = false}) async {
    if (!await _mode.isEnabled()) return const {};
    const cacheKey = 'crypto_rates:inr';
    if (!forceRefresh) {
      final cached = await _mode.cacheStore.read(cacheKey);
      if (cached != null && !cached.isStale) {
        try {
          final decoded = jsonDecode(cached.payloadJson);
          if (decoded is Map<String, dynamic>) {
            return {
              for (final entry in decoded.entries)
                if (entry.value is num) entry.key: (entry.value as num).toDouble(),
            };
          }
        } catch (_) {
          // Fetch live rates below.
        }
      }
    }

    try {
      final resp = await _client.get(
        Uri.https('api.coingecko.com', '/api/v3/simple/price', {
          'ids': 'bitcoin,ethereum,tether,tron,binancecoin,matic-network',
          'vs_currencies': 'inr',
        }),
      );
      if (resp.statusCode != 200) return const {};
      final rates = parseCoinGeckoRates(resp.body);
      final now = DateTime.now();
      await _mode.cacheStore.write(
        OnlineCacheEntry(
          cacheKey: cacheKey,
          providerId: 'coingecko_api',
          queryValue: 'inr_rates',
          payloadJson: jsonEncode(rates),
          source: 'coingecko_api',
          cachedAt: now,
          expiresAt: now.add(rateTtl),
        ),
      );
      return rates;
    } catch (_) {
      return const {};
    }
  }

  Future<RepoResult<CryptoChainSnapshot>> inspectWallet({
    required String chain,
    required String address,
    int walletId = 0,
    bool forceRefresh = false,
  }) async {
    final normalizedChain = chain.trim().toUpperCase();
    final addr = address.trim();
    if (addr.isEmpty) {
      return const RepoFailure('Enter a wallet address first.');
    }
    if (!await _mode.isEnabled()) {
      return const RepoFailure(
        'Online enrichment is disabled — enable it in Settings.',
      );
    }

    final cacheKey = _walletCacheKey(normalizedChain, addr);
    if (!forceRefresh) {
      final cached = await _mode.cacheStore.read(cacheKey);
      if (cached != null && !cached.isStale) {
        try {
          final decoded = jsonDecode(cached.payloadJson);
          if (decoded is Map<String, dynamic>) {
            return RepoSuccess(
              CryptoChainSnapshot.fromJson(
                decoded,
                sourceOverride: '${cached.source} (cached)',
                cachedAt: cached.cachedAt,
              ),
            );
          }
        } catch (_) {
          // Ignore malformed cache and fetch live.
        }
      }
    }

    final RepoResult<CryptoChainSnapshot> result;
    if (normalizedChain == 'BTC') {
      if (!btcAddressPattern.hasMatch(addr)) {
        return const RepoFailure('Invalid BTC address format.');
      }
      result = await _inspectBtc(addr, walletId: walletId);
    } else if (normalizedChain == 'ETH' || normalizedChain == 'BNB' || normalizedChain == 'MATIC') {
      if (!ethAddressPattern.hasMatch(addr)) {
        return RepoFailure('Invalid $normalizedChain EVM 0x address format.');
      }
      result = await _inspectEvm(normalizedChain, addr, walletId: walletId);
    } else if (normalizedChain == 'TRON') {
      if (!tronAddressPattern.hasMatch(addr)) {
        return const RepoFailure('Invalid TRON address format (expected T... 34 chars).');
      }
      result = await _inspectTron(addr, walletId: walletId);
    } else if (normalizedChain == 'USDT') {
      if (tronAddressPattern.hasMatch(addr)) {
        result = await _inspectTronUsdt(addr, walletId: walletId);
      } else if (ethAddressPattern.hasMatch(addr)) {
        result = await _inspectErc20Usdt(addr, walletId: walletId);
      } else {
        return const RepoFailure(
          'Invalid USDT address — enter a TRC20 (T...) or ERC20 (0x...) address.',
        );
      }
    } else {
      return RepoFailure(
        'Chain "$normalizedChain" requires a dedicated RPC/licensed feed (supported live: BTC, ETH, TRON, USDT, BNB, MATIC).',
      );
    }

    if (result is RepoSuccess<CryptoChainSnapshot>) {
      final snap = result.value;
      final now = DateTime.now();
      await _mode.cacheStore.write(
        OnlineCacheEntry(
          cacheKey: cacheKey,
          providerId: snap.source,
          queryValue: '$normalizedChain:$addr',
          payloadJson: jsonEncode(snap.toJson()),
          source: snap.source,
          cachedAt: now,
          expiresAt: now.add(snapshotTtl),
        ),
      );
    }
    return result;
  }

  Future<String?> _readKey(String providerId) async {
    final provider = providerById(providerId);
    if (provider == null) return null;
    final key = await _keyStore.read(provider);
    if (key == null || key.trim().isEmpty) return null;
    return key.trim();
  }

  Future<RepoResult<CryptoChainSnapshot>> _inspectEvm(
    String chain,
    String address, {
    required int walletId,
  }) async {
    final etherscanKey = await _readKey('etherscan');
    if (etherscanKey != null) {
      return _inspectEtherscanV2(
        chain: chain,
        address: address,
        apiKey: etherscanKey,
        walletId: walletId,
      );
    }
    if (chain == 'ETH') {
      return _inspectEth(address, walletId: walletId);
    }
    return RepoFailure(
      'Save etherscan_api_key in Manage API Keys to auto-fetch live $chain balance.',
    );
  }

  Future<RepoResult<CryptoChainSnapshot>> _inspectEtherscanV2({
    required String chain,
    required String address,
    required String apiKey,
    required int walletId,
  }) async {
    const chainIds = {'ETH': '1', 'BNB': '56', 'MATIC': '137'};
    final chainId = chainIds[chain];
    if (chainId == null) {
      return RepoFailure('Unsupported Etherscan v2 chain: $chain');
    }
    try {
      final balResp = await _client.get(
        Uri.https('api.etherscan.io', '/v2/api', {
          'chainid': chainId,
          'module': 'account',
          'action': 'balance',
          'address': address,
          'tag': 'latest',
          'apikey': apiKey,
        }),
      );
      if (balResp.statusCode != 200) {
        return RepoFailure('Etherscan API v2 failed (HTTP ${balResp.statusCode}).');
      }
      final txResp = await _client
          .get(
            Uri.https('api.etherscan.io', '/v2/api', {
              'chainid': chainId,
              'module': 'account',
              'action': 'txlist',
              'address': address,
              'startblock': '0',
              'endblock': '99999999',
              'page': '1',
              'offset': '10',
              'sort': 'desc',
              'apikey': apiKey,
            }),
          )
          .catchError((_) => const OnlineHttpResponse(statusCode: 200, body: '{"result":[]}'));

      final rates = await fetchInrRates();
      return RepoSuccess(
        parseEtherscanResponse(
          balResp.body,
          txResp.statusCode == 200 ? txResp.body : '{"result":[]}',
          chain: chain,
          address: address,
          walletId: walletId,
          inrRate: rates[chain],
        ),
      );
    } on FormatException catch (error) {
      return RepoFailure(error.message);
    } on TimeoutException {
      return RepoFailure('Etherscan API v2 ($chain) timed out.');
    } catch (error) {
      return RepoFailure('Etherscan API v2 ($chain) unavailable: $error');
    }
  }

  Future<RepoResult<CryptoChainSnapshot>> _inspectTron(
    String address, {
    required int walletId,
  }) async {
    final apiKey = await _readKey('trongrid');
    final headers = apiKey == null
        ? const <String, String>{}
        : <String, String>{'TRON-PRO-API-KEY': apiKey};
    final source = apiKey == null ? 'trongrid_public' : 'trongrid_keyed';
    try {
      final accResp = await _client.get(
        Uri.parse('https://api.trongrid.io/v1/accounts/${Uri.encodeComponent(address)}'),
        headers: headers,
      );
      if (accResp.statusCode == 401 || accResp.statusCode == 403) {
        return const RepoFailure('TronGrid rejected credentials/rate limit — add trongrid_api_key in Manage API Keys.');
      }
      if (accResp.statusCode != 200) {
        return RepoFailure('TronGrid account lookup failed (HTTP ${accResp.statusCode}).');
      }
      final txResp = await _client
          .get(
            Uri.parse(
              'https://api.trongrid.io/v1/accounts/${Uri.encodeComponent(address)}/transactions?limit=10&only_confirmed=true',
            ),
            headers: headers,
          )
          .catchError((_) => const OnlineHttpResponse(statusCode: 200, body: '{"data":[]}'));
      final rates = await fetchInrRates();
      return RepoSuccess(
        parseTronResponse(
          accResp.body,
          txResp.statusCode == 200 ? txResp.body : '{"data":[]}',
          address: address,
          walletId: walletId,
          inrRate: rates['TRON'],
          source: source,
        ),
      );
    } on FormatException catch (error) {
      return RepoFailure(error.message);
    } on TimeoutException {
      return const RepoFailure('TronGrid lookup timed out.');
    } catch (error) {
      return RepoFailure('TronGrid lookup unavailable: $error');
    }
  }

  Future<RepoResult<CryptoChainSnapshot>> _inspectTronUsdt(
    String address, {
    required int walletId,
  }) async {
    final apiKey = await _readKey('trongrid');
    final headers = apiKey == null
        ? const <String, String>{}
        : <String, String>{'TRON-PRO-API-KEY': apiKey};
    final source = apiKey == null ? 'trongrid_public' : 'trongrid_keyed';
    try {
      final accResp = await _client.get(
        Uri.parse('https://api.trongrid.io/v1/accounts/${Uri.encodeComponent(address)}'),
        headers: headers,
      );
      if (accResp.statusCode != 200) {
        return RepoFailure('TronGrid USDT lookup failed (HTTP ${accResp.statusCode}).');
      }
      final txResp = await _client
          .get(
            Uri.parse(
              'https://api.trongrid.io/v1/accounts/${Uri.encodeComponent(address)}/transactions/trc20?limit=10&contract_address=$usdtTrc20Contract',
            ),
            headers: headers,
          )
          .catchError((_) => const OnlineHttpResponse(statusCode: 200, body: '{"data":[]}'));
      final rates = await fetchInrRates();
      return RepoSuccess(
        parseTronUsdtResponse(
          accResp.body,
          txResp.statusCode == 200 ? txResp.body : '{"data":[]}',
          address: address,
          walletId: walletId,
          inrRate: rates['USDT'],
          source: source,
        ),
      );
    } on FormatException catch (error) {
      return RepoFailure(error.message);
    } on TimeoutException {
      return const RepoFailure('TronGrid USDT lookup timed out.');
    } catch (error) {
      return RepoFailure('TronGrid USDT lookup unavailable: $error');
    }
  }

  Future<RepoResult<CryptoChainSnapshot>> _inspectErc20Usdt(
    String address, {
    required int walletId,
  }) async {
    final etherscanKey = await _readKey('etherscan');
    final rates = await fetchInrRates();
    final inrRate = rates['USDT'];
    if (etherscanKey != null) {
      try {
        final balResp = await _client.get(
          Uri.https('api.etherscan.io', '/v2/api', {
            'chainid': '1',
            'module': 'account',
            'action': 'tokenbalance',
            'contractaddress': usdtErc20Contract,
            'address': address,
            'tag': 'latest',
            'apikey': etherscanKey,
          }),
        );
        if (balResp.statusCode != 200) {
          return RepoFailure('Etherscan USDT lookup failed (HTTP ${balResp.statusCode}).');
        }
        final decoded = jsonDecode(balResp.body);
        if (decoded is! Map<String, dynamic> || decoded['status']?.toString() != '1') {
          final msg = decoded is Map<String, dynamic>
              ? (decoded['result']?.toString() ?? decoded['message']?.toString() ?? 'Etherscan error')
              : 'Unexpected response';
          return RepoFailure('Etherscan USDT error: $msg');
        }
        final rawUnits = BigInt.tryParse(decoded['result']?.toString() ?? '0') ?? BigInt.zero;
        final balance = rawUnits.toDouble() / 1e6;
        return RepoSuccess(
          CryptoChainSnapshot(
            chain: 'USDT',
            address: address,
            balance: balance,
            unit: 'USDT-ERC20',
            txCount: 0,
            inrRate: inrRate,
            balanceInr: inrRate != null ? balance * inrRate : null,
            source: 'etherscan_v2',
            cachedAt: DateTime.now(),
          ),
        );
      } catch (error) {
        return RepoFailure('Etherscan USDT lookup failed: $error');
      }
    }

    try {
      final resp = await _client.get(
        Uri.parse(
          'https://eth.blockscout.com/api/v2/addresses/${Uri.encodeComponent(address)}/tokens?type=ERC-20',
        ),
      );
      if (resp.statusCode == 404) {
        return RepoSuccess(
          CryptoChainSnapshot(
            chain: 'USDT',
            address: address,
            balance: 0,
            unit: 'USDT-ERC20',
            txCount: 0,
            inrRate: inrRate,
            balanceInr: inrRate != null ? 0 : null,
            source: 'blockscout_api',
            cachedAt: DateTime.now(),
          ),
        );
      }
      if (resp.statusCode != 200) {
        return RepoFailure('Blockscout ERC-20 USDT failed (HTTP ${resp.statusCode}).');
      }
      return RepoSuccess(
        parseBlockscoutUsdtResponse(
          resp.body,
          address: address,
          inrRate: inrRate,
        ),
      );
    } on FormatException catch (error) {
      return RepoFailure(error.message);
    } on TimeoutException {
      return const RepoFailure('Blockscout USDT lookup timed out.');
    } catch (error) {
      return RepoFailure('Blockscout USDT lookup unavailable: $error');
    }
  }

  Future<RepoResult<CryptoChainSnapshot>> _inspectBtc(
    String address, {
    required int walletId,
  }) async {
    try {
      final statsResp = await _client.get(
        Uri.parse('https://blockstream.info/api/address/${Uri.encodeComponent(address)}'),
      );
      if (statsResp.statusCode == 400 || statsResp.statusCode == 404) {
        return RepoFailure('BTC address not found on Blockstream: $address');
      }
      if (statsResp.statusCode != 200) {
        return RepoFailure('Blockstream API failed (HTTP ${statsResp.statusCode}).');
      }

      final txsResp = await _client
          .get(
            Uri.parse('https://blockstream.info/api/address/${Uri.encodeComponent(address)}/txs'),
          )
          .catchError((_) => const OnlineHttpResponse(statusCode: 404, body: '[]'));

      final rates = await fetchInrRates();
      final inrRate = rates['BTC'];
      final snapshot = parseBtcResponse(
        statsResp.body,
        txsResp.statusCode == 200 ? txsResp.body : '[]',
        address: address,
        walletId: walletId,
        inrRate: inrRate,
      );
      return RepoSuccess(snapshot);
    } on FormatException catch (error) {
      return RepoFailure(error.message);
    } on TimeoutException {
      return const RepoFailure('Blockstream BTC lookup timed out.');
    } catch (error) {
      return RepoFailure('Blockstream BTC lookup unavailable: $error');
    }
  }

  Future<RepoResult<CryptoChainSnapshot>> _inspectEth(
    String address, {
    required int walletId,
  }) async {
    try {
      final addrResp = await _client.get(
        Uri.parse('https://eth.blockscout.com/api/v2/addresses/${Uri.encodeComponent(address)}'),
      );
      if (addrResp.statusCode == 404) {
        return RepoFailure('ETH address not found on Blockscout: $address');
      }
      if (addrResp.statusCode != 200) {
        return RepoFailure('Blockscout API failed (HTTP ${addrResp.statusCode}).');
      }

      final txResp = await _client
          .get(
            Uri.parse('https://eth.blockscout.com/api/v2/addresses/${Uri.encodeComponent(address)}/transactions'),
          )
          .catchError((_) => const OnlineHttpResponse(statusCode: 404, body: '{}'));

      final rates = await fetchInrRates();
      final inrRate = rates['ETH'];
      final snapshot = parseEthResponse(
        addrResp.body,
        txResp.statusCode == 200 ? txResp.body : '{}',
        address: address,
        walletId: walletId,
        inrRate: inrRate,
      );
      return RepoSuccess(snapshot);
    } on FormatException catch (error) {
      return RepoFailure(error.message);
    } on TimeoutException {
      return const RepoFailure('Blockscout ETH lookup timed out.');
    } catch (error) {
      return RepoFailure('Blockscout ETH lookup unavailable: $error');
    }
  }

  static Map<String, double> parseCoinGeckoRates(String body) {
    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) return const {};
    double? readInr(String id) {
      final entry = decoded[id];
      if (entry is Map<String, dynamic>) {
        return (entry['inr'] as num?)?.toDouble();
      }
      return null;
    }

    final result = <String, double>{};
    final btc = readInr('bitcoin');
    final eth = readInr('ethereum');
    final usdt = readInr('tether');
    final tron = readInr('tron');
    final bnb = readInr('binancecoin');
    final matic = readInr('matic-network');
    if (btc != null) result['BTC'] = btc;
    if (eth != null) result['ETH'] = eth;
    if (usdt != null) result['USDT'] = usdt;
    if (tron != null) result['TRON'] = tron;
    if (bnb != null) result['BNB'] = bnb;
    if (matic != null) result['MATIC'] = matic;
    return result;
  }

  static CryptoChainSnapshot parseBtcResponse(
    String statsBody,
    String txsBody, {
    required String address,
    int walletId = 0,
    double? inrRate,
  }) {
    final decoded = jsonDecode(statsBody);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Unexpected Blockstream address response');
    }
    final chainStats = decoded['chain_stats'] as Map<String, dynamic>? ?? const {};
    final fundedSats = (chainStats['funded_txo_sum'] as num?)?.toDouble() ?? 0;
    final spentSats = (chainStats['spent_txo_sum'] as num?)?.toDouble() ?? 0;
    final txCount = (chainStats['tx_count'] as num?)?.toInt() ?? 0;

    final receivedBtc = fundedSats / 1e8;
    final sentBtc = spentSats / 1e8;
    final balanceBtc = (fundedSats - spentSats) / 1e8;

    final txs = <CryptoTransaction>[];
    final rawTxs = jsonDecode(txsBody);
    if (rawTxs is List) {
      for (final item in rawTxs.take(10)) {
        if (item is! Map<String, dynamic>) continue;
        final txid = item['txid']?.toString() ?? '';
        if (txid.isEmpty) continue;

        double receivedHere = 0;
        final vout = item['vout'] as List<dynamic>? ?? const [];
        var toAddr = '';
        for (final out in vout) {
          if (out is! Map<String, dynamic>) continue;
          final outAddr = out['scriptpubkey_address']?.toString() ?? '';
          if (toAddr.isEmpty && outAddr.isNotEmpty) toAddr = outAddr;
          if (outAddr == address) {
            receivedHere += (out['value'] as num?)?.toDouble() ?? 0;
          }
        }

        double spentHere = 0;
        var fromAddr = '';
        final vin = item['vin'] as List<dynamic>? ?? const [];
        for (final inp in vin) {
          if (inp is! Map<String, dynamic>) continue;
          final prevout = inp['prevout'];
          if (prevout is Map<String, dynamic>) {
            final inAddr = prevout['scriptpubkey_address']?.toString() ?? '';
            if (fromAddr.isEmpty && inAddr.isNotEmpty) fromAddr = inAddr;
            if (inAddr == address) {
              spentHere += (prevout['value'] as num?)?.toDouble() ?? 0;
            }
          }
        }

        final isIncoming = receivedHere >= spentHere;
        final amountBtc =
            (isIncoming ? (receivedHere - spentHere) : (spentHere - receivedHere)).abs() / 1e8;
        final status = item['status'] as Map<String, dynamic>? ?? const {};
        final blockTime = (status['block_time'] as num?)?.toInt();
        final timestamp = blockTime != null
            ? DateTime.fromMillisecondsSinceEpoch(blockTime * 1000, isUtc: true).toIso8601String()
            : 'unconfirmed';

        txs.add(
          CryptoTransaction(
            walletId: walletId,
            txHash: txid,
            fromAddress: fromAddr,
            toAddress: toAddr,
            asset: 'BTC',
            chain: 'BTC',
            amount: amountBtc,
            valueInr: inrRate != null ? amountBtc * inrRate : 0,
            transactedAt: timestamp,
            direction: isIncoming ? 'incoming' : 'outgoing',
            source: 'blockstream_api',
          ),
        );
      }
    }

    return CryptoChainSnapshot(
      chain: 'BTC',
      address: address,
      balance: balanceBtc,
      unit: 'BTC',
      txCount: txCount,
      totalReceived: receivedBtc,
      totalSent: sentBtc,
      inrRate: inrRate,
      balanceInr: inrRate != null ? balanceBtc * inrRate : null,
      recentTransactions: txs,
      source: 'blockstream_api',
      cachedAt: DateTime.now(),
    );
  }

  static CryptoChainSnapshot parseEthResponse(
    String addrBody,
    String txsBody, {
    required String address,
    int walletId = 0,
    double? inrRate,
  }) {
    final decoded = jsonDecode(addrBody);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Unexpected Blockscout address response');
    }
    final weiBigInt = BigInt.tryParse(decoded['coin_balance']?.toString() ?? '0') ?? BigInt.zero;
    final balanceEth = weiBigInt.toDouble() / math.pow(10, 18);
    final txCount = int.tryParse(decoded['transactions_count']?.toString() ?? '') ??
        (decoded['tx_count'] as num?)?.toInt() ??
        0;

    final txs = <CryptoTransaction>[];
    final txDecoded = jsonDecode(txsBody);
    if (txDecoded is Map<String, dynamic>) {
      final items = txDecoded['items'] as List<dynamic>? ?? const [];
      for (final item in items.take(10)) {
        if (item is! Map<String, dynamic>) continue;
        final hash = item['hash']?.toString() ?? '';
        if (hash.isEmpty) continue;
        final fromObj = item['from'] as Map<String, dynamic>? ?? const {};
        final toObj = item['to'] as Map<String, dynamic>? ?? const {};
        final fromHash = fromObj['hash']?.toString() ?? '';
        final toHash = toObj['hash']?.toString() ?? '';
        final valWei = BigInt.tryParse(item['value']?.toString() ?? '0') ?? BigInt.zero;
        final amountEth = valWei.toDouble() / math.pow(10, 18);
        final incoming = toHash.toLowerCase() == address.toLowerCase();
        txs.add(
          CryptoTransaction(
            walletId: walletId,
            txHash: hash,
            fromAddress: fromHash,
            toAddress: toHash,
            asset: 'ETH',
            chain: 'ETH',
            amount: amountEth,
            valueInr: inrRate != null ? amountEth * inrRate : 0,
            transactedAt: item['timestamp']?.toString() ?? '',
            direction: incoming ? 'incoming' : 'outgoing',
            source: 'blockscout_api',
          ),
        );
      }
    }

    return CryptoChainSnapshot(
      chain: 'ETH',
      address: address,
      balance: balanceEth,
      unit: 'ETH',
      txCount: txCount,
      inrRate: inrRate,
      balanceInr: inrRate != null ? balanceEth * inrRate : null,
      recentTransactions: txs,
      source: 'blockscout_api',
      cachedAt: DateTime.now(),
    );
  }

  static CryptoChainSnapshot parseEtherscanResponse(
    String balanceBody,
    String txsBody, {
    required String chain,
    required String address,
    int walletId = 0,
    double? inrRate,
  }) {
    final decoded = jsonDecode(balanceBody);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Unexpected Etherscan balance response');
    }
    final status = decoded['status']?.toString() ?? '';
    final resultRaw = decoded['result']?.toString() ?? '';
    if (status != '1') {
      final msg = resultRaw.isNotEmpty
          ? resultRaw
          : (decoded['message']?.toString() ?? 'Etherscan API error');
      throw FormatException('Etherscan error: $msg');
    }
    final wei = BigInt.tryParse(resultRaw) ?? BigInt.zero;
    final balance = wei.toDouble() / math.pow(10, 18);

    final txs = <CryptoTransaction>[];
    final txDecoded = jsonDecode(txsBody);
    if (txDecoded is Map<String, dynamic> && txDecoded['result'] is List) {
      final items = txDecoded['result'] as List<dynamic>;
      for (final item in items.take(10)) {
        if (item is! Map<String, dynamic>) continue;
        final hash = item['hash']?.toString() ?? '';
        if (hash.isEmpty) continue;
        final fromHash = item['from']?.toString() ?? '';
        final toHash = item['to']?.toString() ?? '';
        final valWei = BigInt.tryParse(item['value']?.toString() ?? '0') ?? BigInt.zero;
        final amount = valWei.toDouble() / math.pow(10, 18);
        final tsSec = int.tryParse(item['timeStamp']?.toString() ?? '');
        final ts = tsSec != null
            ? DateTime.fromMillisecondsSinceEpoch(tsSec * 1000, isUtc: true).toIso8601String()
            : '';
        final incoming = toHash.toLowerCase() == address.toLowerCase();
        txs.add(
          CryptoTransaction(
            walletId: walletId,
            txHash: hash,
            fromAddress: fromHash,
            toAddress: toHash,
            asset: chain,
            chain: chain,
            amount: amount,
            valueInr: inrRate != null ? amount * inrRate : 0,
            transactedAt: ts,
            direction: incoming ? 'incoming' : 'outgoing',
            source: 'etherscan_v2',
          ),
        );
      }
    }

    return CryptoChainSnapshot(
      chain: chain,
      address: address,
      balance: balance,
      unit: chain,
      txCount: txs.length,
      inrRate: inrRate,
      balanceInr: inrRate != null ? balance * inrRate : null,
      recentTransactions: txs,
      source: 'etherscan_v2',
      cachedAt: DateTime.now(),
    );
  }

  static CryptoChainSnapshot parseTronResponse(
    String accountBody,
    String txsBody, {
    required String address,
    int walletId = 0,
    double? inrRate,
    String source = 'trongrid_public',
  }) {
    final decoded = jsonDecode(accountBody);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Unexpected TronGrid account response');
    }
    final data = decoded['data'] as List<dynamic>? ?? const [];
    final account = data.isNotEmpty && data.first is Map<String, dynamic>
        ? data.first as Map<String, dynamic>
        : const <String, dynamic>{};
    final sun = (account['balance'] as num?)?.toDouble() ?? 0;
    final balanceTrx = sun / 1e6;

    final txs = <CryptoTransaction>[];
    final txDecoded = jsonDecode(txsBody);
    if (txDecoded is Map<String, dynamic> && txDecoded['data'] is List) {
      for (final item in (txDecoded['data'] as List<dynamic>).take(10)) {
        if (item is! Map<String, dynamic>) continue;
        final txHash = item['txID']?.toString() ?? '';
        if (txHash.isEmpty) continue;
        final tsMs = (item['block_timestamp'] as num?)?.toInt();
        final ts = tsMs != null
            ? DateTime.fromMillisecondsSinceEpoch(tsMs, isUtc: true).toIso8601String()
            : '';
        final rawData = item['raw_data'] as Map<String, dynamic>? ?? const {};
        final contracts = rawData['contract'] as List<dynamic>? ?? const [];
        final firstContract = contracts.isNotEmpty && contracts.first is Map<String, dynamic>
            ? contracts.first as Map<String, dynamic>
            : const <String, dynamic>{};
        final param = firstContract['parameter'] as Map<String, dynamic>? ?? const {};
        final valMap = param['value'] as Map<String, dynamic>? ?? const {};
        final amountTrx = ((valMap['amount'] as num?)?.toDouble() ?? 0) / 1e6;
        final fromAddr = valMap['owner_address']?.toString() ?? '';
        final toAddr = valMap['to_address']?.toString() ?? '';
        txs.add(
          CryptoTransaction(
            walletId: walletId,
            txHash: txHash,
            fromAddress: fromAddr,
            toAddress: toAddr,
            asset: 'TRX',
            chain: 'TRON',
            amount: amountTrx,
            valueInr: inrRate != null ? amountTrx * inrRate : 0,
            transactedAt: ts,
            direction: toAddr == address ? 'incoming' : 'outgoing',
            source: source,
          ),
        );
      }
    }

    return CryptoChainSnapshot(
      chain: 'TRON',
      address: address,
      balance: balanceTrx,
      unit: 'TRX',
      txCount: txs.length,
      inrRate: inrRate,
      balanceInr: inrRate != null ? balanceTrx * inrRate : null,
      recentTransactions: txs,
      source: source,
      cachedAt: DateTime.now(),
    );
  }

  static CryptoChainSnapshot parseTronUsdtResponse(
    String accountBody,
    String txsBody, {
    required String address,
    int walletId = 0,
    double? inrRate,
    String source = 'trongrid_public',
  }) {
    final decoded = jsonDecode(accountBody);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Unexpected TronGrid USDT account response');
    }
    final data = decoded['data'] as List<dynamic>? ?? const [];
    final account = data.isNotEmpty && data.first is Map<String, dynamic>
        ? data.first as Map<String, dynamic>
        : const <String, dynamic>{};
    var balanceUsdt = 0.0;
    final trc20List = account['trc20'] as List<dynamic>? ?? const [];
    for (final entry in trc20List) {
      if (entry is Map<String, dynamic> && entry.containsKey(usdtTrc20Contract)) {
        final raw = BigInt.tryParse(entry[usdtTrc20Contract]?.toString() ?? '0') ?? BigInt.zero;
        balanceUsdt = raw.toDouble() / 1e6;
        break;
      }
    }

    final txs = <CryptoTransaction>[];
    final txDecoded = jsonDecode(txsBody);
    if (txDecoded is Map<String, dynamic> && txDecoded['data'] is List) {
      for (final item in (txDecoded['data'] as List<dynamic>).take(10)) {
        if (item is! Map<String, dynamic>) continue;
        final txHash = item['transaction_id']?.toString() ?? '';
        if (txHash.isEmpty) continue;
        final fromAddr = item['from']?.toString() ?? '';
        final toAddr = item['to']?.toString() ?? '';
        final raw = BigInt.tryParse(item['value']?.toString() ?? '0') ?? BigInt.zero;
        final amount = raw.toDouble() / 1e6;
        final tsMs = (item['block_timestamp'] as num?)?.toInt();
        final ts = tsMs != null
            ? DateTime.fromMillisecondsSinceEpoch(tsMs, isUtc: true).toIso8601String()
            : '';
        txs.add(
          CryptoTransaction(
            walletId: walletId,
            txHash: txHash,
            fromAddress: fromAddr,
            toAddress: toAddr,
            asset: 'USDT',
            chain: 'USDT',
            amount: amount,
            valueInr: inrRate != null ? amount * inrRate : 0,
            transactedAt: ts,
            direction: toAddr == address ? 'incoming' : 'outgoing',
            source: source,
          ),
        );
      }
    }

    return CryptoChainSnapshot(
      chain: 'USDT',
      address: address,
      balance: balanceUsdt,
      unit: 'USDT-TRC20',
      txCount: txs.length,
      inrRate: inrRate,
      balanceInr: inrRate != null ? balanceUsdt * inrRate : null,
      recentTransactions: txs,
      source: source,
      cachedAt: DateTime.now(),
    );
  }

  static CryptoChainSnapshot parseBlockscoutUsdtResponse(
    String tokensBody, {
    required String address,
    double? inrRate,
  }) {
    final decoded = jsonDecode(tokensBody);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Unexpected Blockscout token list response');
    }
    var balanceUsdt = 0.0;
    final items = decoded['items'] as List<dynamic>? ?? const [];
    for (final item in items) {
      if (item is! Map<String, dynamic>) continue;
      final token = item['token'] as Map<String, dynamic>? ?? const {};
      final contract = (token['address']?.toString() ?? '').toLowerCase();
      if (contract == usdtErc20Contract) {
        final raw = BigInt.tryParse(item['value']?.toString() ?? '0') ?? BigInt.zero;
        balanceUsdt = raw.toDouble() / 1e6;
        break;
      }
    }
    return CryptoChainSnapshot(
      chain: 'USDT',
      address: address,
      balance: balanceUsdt,
      unit: 'USDT-ERC20',
      txCount: 0,
      inrRate: inrRate,
      balanceInr: inrRate != null ? balanceUsdt * inrRate : null,
      source: 'blockscout_api',
      cachedAt: DateTime.now(),
    );
  }
}
