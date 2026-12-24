/// Encrypted local drafts — for scans, voice notes and staged imports that
/// must survive while the real shards are offline.
///
/// Crypto: AES-256-CBC with a random 16-byte IV per draft plus HMAC-SHA256 over
/// `iv || ciphertext`. The 64-byte key material is generated once with
/// [Random.secure] and stored in Android Keystore-backed preferences / the iOS
/// Keychain via `flutter_secure_storage`. Drafts never enter a shard and are
/// never sent to the Rust engine until the operator saves them explicitly.
library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../models/draft.dart';
import '../../models/record.dart';
import 'local_database.dart';
import 'package:fbi_intel/core/result.dart';

class DraftStore {
  DraftStore._();

  static final DraftStore instance = DraftStore._();

  static const String _keyName = 'fbi.drafts.aes_key.v1';

  final FlutterSecureStorage _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  Future<Uint8List> _keyMaterial() async {
    final stored = await _storage.read(key: _keyName);
    if (stored != null) {
      final decoded = base64Decode(stored);
      if (decoded.length == 64) return Uint8List.fromList(decoded);
    }

    final random = Random.secure();
    final bytes = Uint8List(64);
    for (var i = 0; i < bytes.length; i++) {
      bytes[i] = random.nextInt(256);
    }
    await _storage.write(key: _keyName, value: base64Encode(bytes));
    return bytes;
  }

  Future<RepoResult<int>> save({
    required String kind,
    required String title,
    required Map<String, dynamic> data,
  }) async {
    final db = LocalDatabase.db;
    if (db == null) {
      return const RepoFailure('Local database is not available');
    }
    try {
      final material = await _keyMaterial();
      final encKey = enc.Key(material.sublist(0, 32));
      final macKey = material.sublist(32, 64);
      final iv = enc.IV.fromSecureRandom(16);
      final cipher = enc.Encrypter(enc.AES(encKey, mode: enc.AESMode.cbc))
          .encrypt(jsonEncode(data), iv: iv);
      final mac = Hmac(
        sha256,
        macKey,
      ).convert(<int>[...iv.bytes, ...cipher.bytes]).toString();
      final envelope = jsonEncode(<String, String>{
        'v': '1',
        'iv': iv.base64,
        'ct': cipher.base64,
        'mac': mac,
      });
      final now = DateTime.now().toUtc().toIso8601String();
      final id = await db.insert('encrypted_drafts', <String, Object?>{
        'kind': kind,
        'title': title.trim().isEmpty ? kind : title.trim(),
        'cipher_json': envelope,
        'created_at': now,
        'updated_at': now,
      });
      return RepoSuccess(id);
    } catch (error) {
      return RepoFailure('Could not encrypt the draft: $error');
    }
  }

  Future<RepoResult<List<DraftSummary>>> list({String? kind}) async {
    final db = LocalDatabase.db;
    if (db == null) {
      return const RepoFailure('Local database is not available');
    }
    try {
      final rows = await db.query(
        'encrypted_drafts',
        columns: const <String>['id', 'kind', 'title', 'created_at'],
        where: kind == null ? null : 'kind = ?',
        whereArgs: kind == null ? null : <Object?>[kind],
        orderBy: 'id DESC',
      );
      return RepoSuccess(
        rows
            .map(
              (row) => DraftSummary(
                id: (row['id'] as num?)?.toInt() ?? 0,
                kind: row['kind']?.toString() ?? '',
                title: row['title']?.toString() ?? '',
                createdAt: row['created_at']?.toString() ?? '',
              ),
            )
            .toList(),
      );
    } catch (error) {
      return RepoFailure('Could not read drafts: $error');
    }
  }

  Future<RepoResult<Map<String, dynamic>>> read(int id) async {
    final db = LocalDatabase.db;
    if (db == null) {
      return const RepoFailure('Local database is not available');
    }
    try {
      final rows = await db.query(
        'encrypted_drafts',
        columns: const <String>['cipher_json'],
        where: 'id = ?',
        whereArgs: <Object?>[id],
        limit: 1,
      );
      if (rows.isEmpty) return const RepoFailure('Draft not found');
      final envelope = jsonDecode(
        rows.first['cipher_json']!.toString(),
      ) as Map<String, dynamic>;
      final material = await _keyMaterial();
      final encKey = enc.Key(material.sublist(0, 32));
      final macKey = material.sublist(32, 64);
      final iv = enc.IV.fromBase64(envelope['iv']!.toString());
      final cipher = enc.Encrypted.fromBase64(envelope['ct']!.toString());
      final expected = envelope['mac']!.toString();
      final actual = Hmac(
        sha256,
        macKey,
      ).convert(<int>[...iv.bytes, ...cipher.bytes]).toString();
      if (!_constantTimeEquals(expected, actual)) {
        return const RepoFailure('Draft integrity check failed');
      }
      final plain = enc.Encrypter(enc.AES(encKey, mode: enc.AESMode.cbc))
          .decrypt(cipher, iv: iv);
      final decoded = jsonDecode(plain);
      if (decoded is! Map<String, dynamic>) {
        return const RepoFailure('Draft payload is not an object');
      }
      return RepoSuccess(decoded);
    } catch (error) {
      return RepoFailure('Could not open the draft: $error');
    }
  }

  Future<RepoResult<bool>> delete(int id) async {
    final db = LocalDatabase.db;
    if (db == null) {
      return const RepoFailure('Local database is not available');
    }
    try {
      final removed = await db.delete(
        'encrypted_drafts',
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
      return RepoSuccess(removed > 0);
    } catch (error) {
      return RepoFailure('Could not delete the draft: $error');
    }
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}
