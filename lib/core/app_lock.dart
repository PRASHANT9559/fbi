/// Per-install app lock credential storage and verification.
///
/// The PIN is never stored in plaintext and there is no universal fallback.
/// A random 16-byte salt from [Random.secure] is combined with the operator's
/// 6-digit PIN through PBKDF2-HMAC-SHA256 (using the existing `crypto`
/// package) and the result is kept in Android Keystore-backed preferences /
/// the iOS Keychain via `flutter_secure_storage`. Failed attempts and the
/// lockout deadline are persisted alongside the credential so restarting the
/// app does not reset the throttle.
library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

enum LockVerificationStatus {
  success,
  wrongPin,
  lockedOut,
  notEnrolled,
  unavailable,
}

class LockVerificationResult {
  const LockVerificationResult(this.status, {this.remaining = Duration.zero});

  final LockVerificationStatus status;
  final Duration remaining;
}

class AppLock {
  AppLock._();

  static final AppLock instance = AppLock._();

  static const String _recordKey = 'fbi.app_lock.v1';
  static const int pinLength = 6;
  static const int _iterations = 25000;
  static const int _saltLength = 16;
  static const int _recordVersion = 1;
  static const int _delayAfterAttempts = 5;
  static const int _longDelayAfterAttempts = 10;
  static const int _maxIterations = 1000000;

  final FlutterSecureStorage _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  Future<bool> isEnrolled() async {
    final record = await _readRecord();
    return record != null && _hasCredential(record);
  }

  Future<Duration> remainingLockout() async {
    final record = await _readRecord();
    if (record == null) return Duration.zero;
    final lockedUntilMs = (record['lockedUntilMs'] as num?)?.toInt() ?? 0;
    final remaining = lockedUntilMs - DateTime.now().millisecondsSinceEpoch;
    return remaining > 0 ? Duration(milliseconds: remaining) : Duration.zero;
  }

  Future<void> enroll(String pin) async {
    if (!_isValidPin(pin)) {
      throw ArgumentError('PIN must be $pinLength digits');
    }
    final random = Random.secure();
    final salt = Uint8List(_saltLength);
    for (var i = 0; i < salt.length; i++) {
      salt[i] = random.nextInt(256);
    }
    final hash = base64Decode(await _derivePinHash(pin, salt, _iterations));
    final record = <String, dynamic>{
      'v': _recordVersion,
      'salt': base64Encode(salt),
      'iterations': _iterations,
      'hash': base64Encode(hash),
      'failedAttempts': 0,
      'lockedUntilMs': 0,
    };
    await _writeRecord(record);
  }

  Future<LockVerificationResult> verify(String pin) async {
    final record = await _readRecord();
    if (record == null || !_hasCredential(record)) {
      return const LockVerificationResult(LockVerificationStatus.notEnrolled);
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    final lockedUntilMs = (record['lockedUntilMs'] as num?)?.toInt() ?? 0;
    if (lockedUntilMs > now) {
      return LockVerificationResult(
        LockVerificationStatus.lockedOut,
        remaining: Duration(milliseconds: lockedUntilMs - now),
      );
    }

    if (!_isValidPin(pin)) {
      return const LockVerificationResult(LockVerificationStatus.wrongPin);
    }

    try {
      final salt = base64Decode(record['salt']! as String);
      final expected = base64Decode(record['hash']! as String);
      final iterations = (record['iterations'] as num).toInt();
      if (iterations < 1 || iterations > _maxIterations) {
        return const LockVerificationResult(LockVerificationStatus.unavailable);
      }
      final actual = base64Decode(await _derivePinHash(pin, salt, iterations));
      if (_constantTimeEquals(expected, actual)) {
        record['failedAttempts'] = 0;
        record['lockedUntilMs'] = 0;
        await _writeRecord(record);
        return const LockVerificationResult(LockVerificationStatus.success);
      }

      final failed = ((record['failedAttempts'] as num?)?.toInt() ?? 0) + 1;
      record['failedAttempts'] = failed;
      Duration? lockout;
      if (failed >= _longDelayAfterAttempts) {
        lockout = const Duration(minutes: 5);
      } else if (failed >= _delayAfterAttempts) {
        lockout = const Duration(seconds: 30);
      }
      if (lockout != null) {
        record['lockedUntilMs'] = DateTime.now()
            .add(lockout)
            .millisecondsSinceEpoch;
      }
      await _writeRecord(record);
      if (lockout != null) {
        return LockVerificationResult(
          LockVerificationStatus.lockedOut,
          remaining: lockout,
        );
      }
      return const LockVerificationResult(LockVerificationStatus.wrongPin);
    } catch (_) {
      return const LockVerificationResult(LockVerificationStatus.unavailable);
    }
  }

  Future<Map<String, dynamic>?> _readRecord() async {
    final raw = await _storage.read(key: _recordKey);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } on FormatException {
      return null;
    }
    return null;
  }

  Future<void> _writeRecord(Map<String, dynamic> record) {
    return _storage.write(key: _recordKey, value: jsonEncode(record));
  }

  static bool _hasCredential(Map<String, dynamic> record) {
    return (record['v'] as num?)?.toInt() == _recordVersion &&
        record['salt'] is String &&
        record['hash'] is String &&
        record['iterations'] is num;
  }

  static bool _isValidPin(String pin) {
    if (pin.length != pinLength) return false;
    for (final unit in pin.codeUnits) {
      if (unit < 0x30 || unit > 0x39) return false;
    }
    return true;
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}

Future<String> _derivePinHash(String pin, Uint8List salt, int iterations) {
  return compute(_derivePinHashSync, <String, Object>{
    'pin': pin,
    'salt': salt,
    'iterations': iterations,
  });
}

String _derivePinHashSync(Map<String, Object> input) {
  final pin = input['pin']! as String;
  final salt = input['salt']! as Uint8List;
  final iterations = input['iterations']! as int;
  return base64Encode(_pbkdf2HmacSha256(pin, salt, iterations));
}

Uint8List _pbkdf2HmacSha256(String pin, Uint8List salt, int iterations) {
  final hmac = Hmac(sha256, utf8.encode(pin));
  final firstBlock = Uint8List(salt.length + 4)
    ..setRange(0, salt.length, salt)
    ..setRange(salt.length, salt.length + 4, const <int>[0, 0, 0, 1]);
  var u = Uint8List.fromList(hmac.convert(firstBlock).bytes);
  final derived = Uint8List.fromList(u);
  for (var i = 1; i < iterations; i++) {
    u = Uint8List.fromList(hmac.convert(u).bytes);
    for (var j = 0; j < derived.length; j++) {
      derived[j] ^= u[j];
    }
  }
  return derived;
}
