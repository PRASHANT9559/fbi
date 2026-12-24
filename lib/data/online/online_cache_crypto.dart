/// At-rest encryption for the opt-in online enrichment cache.
///
/// The cache stores subject queries and third-party lookup results that can
/// contain personal data. `SqliteOnlineCacheStore` therefore stores:
///  * a keyed lookup token instead of the raw cache key,
///  * AES-256-CBC ciphertext + HMAC-SHA256 envelopes for `query_value` and
///    `payload_json`.
///
/// Key material: 64 random bytes (32 encryption + 32 MAC) generated once with
/// [Random.secure] and saved in Android Keystore-backed preferences / the iOS
/// Keychain through `flutter_secure_storage`.
library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class OnlineCacheCrypto {
  OnlineCacheCrypto._();

  static final OnlineCacheCrypto instance = OnlineCacheCrypto._();

  static const String _keyName = 'fbi.online_cache.aes_key.v1';
  static const int _keyLength = 64;

  final FlutterSecureStorage _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  Uint8List? _material;

  Future<Uint8List> _keyMaterial() async {
    final cached = _material;
    if (cached != null) return cached;

    final stored = await _storage.read(key: _keyName);
    if (stored != null) {
      try {
        final decoded = base64Decode(stored);
        if (decoded.length == _keyLength) {
          final bytes = Uint8List.fromList(decoded);
          _material = bytes;
          return bytes;
        }
      } on FormatException {
        // Fall through and replace unreadable key material.
      }
    }

    final random = Random.secure();
    final bytes = Uint8List(_keyLength);
    for (var i = 0; i < bytes.length; i++) {
      bytes[i] = random.nextInt(256);
    }
    await _storage.write(key: _keyName, value: base64Encode(bytes));
    _material = bytes;
    return bytes;
  }

  /// Deterministic, keyed lookup token stored in `cache_key` instead of the
  /// raw subject query. The raw key never touches SQLite.
  Future<String> lookupToken(String cacheKey) async {
    final material = await _keyMaterial();
    final macKey = material.sublist(32, 64);
    final digest = Hmac(
      sha256,
      macKey,
    ).convert(utf8.encode('fbi.online_cache.key.v1:$cacheKey'));
    return 'v1:$digest';
  }

  Future<String> encrypt(String plaintext) async {
    final material = await _keyMaterial();
    final encKey = enc.Key(material.sublist(0, 32));
    final macKey = material.sublist(32, 64);
    final iv = enc.IV.fromSecureRandom(16);
    final cipher = enc.Encrypter(
      enc.AES(encKey, mode: enc.AESMode.cbc),
    ).encrypt(plaintext, iv: iv);
    final mac = Hmac(
      sha256,
      macKey,
    ).convert(<int>[...iv.bytes, ...cipher.bytes]).toString();
    return jsonEncode(<String, String>{
      'v': '1',
      'iv': iv.base64,
      'ct': cipher.base64,
      'mac': mac,
    });
  }

  /// Returns null when [stored] is not a valid envelope or fails integrity
  /// verification. Callers treat that as a cache miss, never as plaintext.
  Future<String?> decrypt(String stored) async {
    try {
      final decoded = jsonDecode(stored);
      if (decoded is! Map<String, dynamic>) return null;
      if (decoded['v']?.toString() != '1') return null;
      final ivB64 = decoded['iv']?.toString();
      final ctB64 = decoded['ct']?.toString();
      final expected = decoded['mac']?.toString();
      if (ivB64 == null || ctB64 == null || expected == null) return null;

      final material = await _keyMaterial();
      final encKey = enc.Key(material.sublist(0, 32));
      final macKey = material.sublist(32, 64);
      final iv = enc.IV.fromBase64(ivB64);
      final cipher = enc.Encrypted.fromBase64(ctB64);
      final actual = Hmac(
        sha256,
        macKey,
      ).convert(<int>[...iv.bytes, ...cipher.bytes]).toString();
      if (!_constantTimeEquals(expected, actual)) return null;
      return enc.Encrypter(
        enc.AES(encKey, mode: enc.AESMode.cbc),
      ).decrypt(cipher, iv: iv);
    } catch (_) {
      return null;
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
