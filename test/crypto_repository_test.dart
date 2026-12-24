import 'package:fbi_intel/data/offline/crypto_repository.dart';
import 'package:fbi_intel/models/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('InMemoryCryptoRepository', () {
    test('starts empty — no fabricated wallets or transactions', () async {
      final repo = InMemoryCryptoRepository();
      final profile = await repo.load();
      expect(profile.wallets, isEmpty);
      expect(profile.transactions, isEmpty);
      expect(profile.alerts, isEmpty);
      expect(profile.exchanges, isEmpty);
    });

    test('adds a manual wallet with a source label', () async {
      final repo = InMemoryCryptoRepository();
      final id = await repo.addWallet(const CryptoWallet(
        userUid: 42,
        chain: 'BTC',
        address: 'bc1qxyz1234567890',
        dataSource: 'manual',
      ));
      expect(id, greaterThan(0));
      final profile = await repo.load();
      expect(profile.wallets.single.address, 'bc1qxyz1234567890');
      expect(profile.wallets.single.dataSource, 'manual');
      expect(profile.transactionCount(id), 0);
    });

    test('deleting a wallet removes its transactions and alerts', () async {
      final repo = InMemoryCryptoRepository();
      final id = await repo.addWallet(const CryptoWallet(
        userUid: 42,
        chain: 'ETH',
        address: '0xabc123',
      ));
      await repo.addTransaction(CryptoTransaction(
        walletId: id,
        txHash: '0xdeadbeef',
        amount: 1.5,
      ));
      expect((await repo.load()).transactions, hasLength(1));
      expect(await repo.deleteWallet(id), isTrue);
      final profile = await repo.load();
      expect(profile.wallets, isEmpty);
      expect(profile.transactions, isEmpty);
    });

    test('persists auto-fetched wallet balance snapshot', () async {
      final repo = InMemoryCryptoRepository();
      final id = await repo.addWallet(const CryptoWallet(
        userUid: 42,
        chain: 'TRON',
        address: 'T9yD14Nj9j7xAB4dbGeiX9h8unkKHxuWwb',
      ));
      final updated = await repo.updateWalletSnapshot(
        id,
        balance: 125.5,
        balanceInr: 1500.0,
        txCount: 7,
        balanceSource: 'trongrid_keyed',
        lastSyncedAt: '2026-04-01T10:00:00Z',
      );
      expect(updated, isTrue);
      final wallet = (await repo.load()).wallets.single;
      expect(wallet.cachedBalance, 125.5);
      expect(wallet.cachedBalanceInr, 1500.0);
      expect(wallet.cachedTxCount, 7);
      expect(wallet.balanceSource, 'trongrid_keyed');
      expect(wallet.lastSyncedAt, '2026-04-01T10:00:00Z');
    });
  });
}
