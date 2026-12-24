/// PIN pad + biometric shortcut for the app lock.
///
/// The first launch forces the operator to enroll a per-install 6-digit PIN.
/// Only a salted PBKDF2-HMAC-SHA256 hash is stored (see `AppLock`); there is
/// no hard-coded universal PIN and no decoy bypass. Biometric unlock is wired
/// by the app root through `local_auth` and is only offered after enrollment.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:fbi_intel/core/app_lock.dart';
import 'package:fbi_intel/theme/fbi_theme.dart';

class LockScreen extends StatefulWidget {
  const LockScreen({
    super.key,
    this.onUnlock,
    this.onFingerprint,
  });

  final VoidCallback? onUnlock;
  final VoidCallback? onFingerprint;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  static const int _pinLength = AppLock.pinLength;

  String _enteredPin = '';
  String? _message;
  bool _isError = false;
  bool _loading = true;
  bool _verifying = false;
  bool _enrolled = false;
  bool _enrollConfirm = false;
  String? _pendingEnrollmentPin;
  bool _storageUnavailable = false;
  DateTime? _lockedUntil;
  Timer? _lockoutTimer;

  @override
  void initState() {
    super.initState();
    unawaited(_bootstrap());
  }

  @override
  void dispose() {
    _lockoutTimer?.cancel();
    super.dispose();
  }

  bool get _isLocked =>
      _lockedUntil != null && DateTime.now().isBefore(_lockedUntil!);

  bool get _busy =>
      _loading || _verifying || _storageUnavailable || _isLocked;

  bool get _canUseBiometrics => _enrolled && !_busy;

  Duration get _lockRemaining {
    final until = _lockedUntil;
    if (until == null) return Duration.zero;
    final diff = until.difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }

  String get _statusText {
    if (_loading) return 'CHECKING SECURE STORAGE';
    if (_storageUnavailable) return 'SECURE STORAGE UNAVAILABLE';
    if (_isLocked) {
      return 'LOCKED — TRY AGAIN IN ${_formatDuration(_lockRemaining)}';
    }
    if (_verifying) return 'VERIFYING...';
    if (_message != null) return _message!;
    if (!_enrolled) {
      return _enrollConfirm
          ? 'CONFIRM YOUR NEW PIN'
          : 'CREATE A ${_pinLength}-DIGIT SECURITY PIN';
    }
    return 'ENTER SECURITY PIN';
  }

  Future<void> _bootstrap() async {
    bool enrolled;
    Duration remaining;
    try {
      enrolled = await AppLock.instance.isEnrolled();
      remaining = enrolled
          ? await AppLock.instance.remainingLockout()
          : Duration.zero;
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _storageUnavailable = true;
        _isError = true;
        _message = null;
      });
      return;
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _enrolled = enrolled;
      if (remaining > Duration.zero) {
        _lockedUntil = DateTime.now().add(remaining);
      }
    });
    if (remaining > Duration.zero) {
      _startLockoutTimer();
    }
  }

  void _startLockoutTimer() {
    _lockoutTimer?.cancel();
    _lockoutTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final until = _lockedUntil;
      if (until == null || !DateTime.now().isBefore(until)) {
        timer.cancel();
        setState(() {
          _lockedUntil = null;
          _message = null;
          _isError = false;
        });
      } else {
        setState(() {});
      }
    });
  }

  void _handleDigit(String digit) {
    if (_busy) return;
    if (_enteredPin.length >= _pinLength) return;
    final next = _enteredPin + digit;
    setState(() {
      _enteredPin = next;
      _isError = false;
      _message = null;
    });
    if (next.length == _pinLength) {
      unawaited(_submitPin(next));
    }
  }

  void _handleBackspace() {
    if (_busy) return;
    setState(() {
      if (_enteredPin.isNotEmpty) {
        _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
      }
      _isError = false;
      _message = null;
    });
  }

  Future<void> _submitPin(String pin) async {
    if (!_enrolled) {
      await _submitEnrollmentPin(pin);
      return;
    }

    setState(() {
      _verifying = true;
      _isError = false;
      _message = null;
    });

    LockVerificationResult result;
    try {
      result = await AppLock.instance.verify(pin);
    } catch (_) {
      result = const LockVerificationResult(LockVerificationStatus.unavailable);
    }
    if (!mounted) return;

    switch (result.status) {
      case LockVerificationStatus.success:
        setState(() {
          _enteredPin = '';
          _verifying = false;
          _isError = false;
          _message = null;
        });
        widget.onUnlock?.call();
        return;
      case LockVerificationStatus.wrongPin:
        setState(() {
          _enteredPin = '';
          _verifying = false;
          _isError = true;
          _message = 'INVALID PIN — ACCESS DENIED';
        });
        return;
      case LockVerificationStatus.lockedOut:
        setState(() {
          _enteredPin = '';
          _verifying = false;
          _isError = true;
          _message = null;
          _lockedUntil = DateTime.now().add(result.remaining);
        });
        _startLockoutTimer();
        return;
      case LockVerificationStatus.notEnrolled:
        setState(() {
          _enteredPin = '';
          _verifying = false;
          _enrolled = false;
          _enrollConfirm = false;
          _pendingEnrollmentPin = null;
          _isError = false;
          _message = null;
        });
        return;
      case LockVerificationStatus.unavailable:
        setState(() {
          _enteredPin = '';
          _verifying = false;
          _isError = true;
          _message = 'SECURE STORAGE UNAVAILABLE — TRY AGAIN';
        });
        return;
    }
  }

  Future<void> _submitEnrollmentPin(String pin) async {
    if (!_enrollConfirm) {
      setState(() {
        _pendingEnrollmentPin = pin;
        _enrollConfirm = true;
        _enteredPin = '';
        _isError = false;
        _message = null;
      });
      return;
    }

    if (_pendingEnrollmentPin != pin) {
      setState(() {
        _pendingEnrollmentPin = null;
        _enrollConfirm = false;
        _enteredPin = '';
        _isError = true;
        _message = 'PINs DID NOT MATCH — START AGAIN';
      });
      return;
    }

    setState(() {
      _verifying = true;
      _isError = false;
      _message = null;
    });
    try {
      await AppLock.instance.enroll(pin);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _verifying = false;
        _pendingEnrollmentPin = null;
        _enrollConfirm = false;
        _enteredPin = '';
        _isError = true;
        _message = 'COULD NOT SAVE PIN — TRY AGAIN';
      });
      return;
    }
    if (!mounted) return;
    setState(() {
      _verifying = false;
      _enrolled = true;
      _pendingEnrollmentPin = null;
      _enrollConfirm = false;
      _enteredPin = '';
      _isError = false;
      _message = 'PIN SET — ENTER TO UNLOCK';
    });
  }

  static String _formatDuration(Duration duration) {
    final totalSeconds = duration.inSeconds < 1 ? 1 : duration.inSeconds;
    final minutes = totalSeconds ~/ 60;
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  Widget _keypadButton(String number) {
    return Opacity(
      opacity: _busy ? 0.4 : 1,
      child: Material(
        color: FbiColors.surfaceElevated,
        shape: const CircleBorder(
          side: BorderSide(color: FbiColors.surfaceHighlight),
        ),
        child: InkWell(
          onTap: () => _handleDigit(number),
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 64,
            height: 64,
            child: Center(
              child: Text(
                number,
                style: FbiText.titleLarge.copyWith(
                  fontSize: 22,
                  fontFamily: 'monospace',
                  color: FbiColors.textPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _circleAction({
    required IconData icon,
    required String tooltip,
    required VoidCallback? onClick,
    required Color color,
  }) {
    final effectiveColor =
        onClick == null ? color.withValues(alpha: 0.3) : color;
    return Material(
      color: FbiColors.surfaceElevated,
      shape: CircleBorder(
        side: BorderSide(color: effectiveColor.withValues(alpha: 0.5)),
      ),
      child: InkWell(
        onTap: onClick,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 64,
          height: 64,
          child: Icon(icon, size: 30, color: effectiveColor),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: FbiColors.bgBase,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Header / security crest
              Column(
                children: [
                  Image.asset(
                    'assets/logo.png',
                    width: 120,
                    height: 120,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'FIELD-BASED INTELLIGENCE',
                    textAlign: TextAlign.center,
                    style: FbiText.displayLarge.copyWith(
                      fontSize: 18,
                      letterSpacing: 2,
                      color: FbiColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TacticalBadge(
                        text: 'CLASSIFIED',
                        color: FbiColors.alertCrimson,
                      ),
                      SizedBox(width: 6),
                      TacticalBadge(
                        text: 'AIR-GAPPED',
                        color: FbiColors.accentCyan,
                      ),
                    ],
                  ),
                ],
              ),

              // PIN feedback
              Column(
                children: [
                  Text(
                    _statusText,
                    textAlign: TextAlign.center,
                    style: FbiText.labelLarge.copyWith(
                      color: _isError
                          ? FbiColors.alertCrimson
                          : FbiColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(_pinLength, (index) {
                      final filled = index < _enteredPin.length;
                      final dotColor = _isError
                          ? FbiColors.alertCrimson
                          : filled
                              ? FbiColors.accentCyan
                              : FbiColors.surfaceElevated;
                      return Container(
                        width: 16,
                        height: 16,
                        margin: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: dotColor,
                          border: Border.all(
                            color: filled
                                ? FbiColors.accentCyan
                                : FbiColors.surfaceHighlight,
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              ),

              // Keypad
              Column(
                children: [
                  for (final row in [
                    ['1', '2', '3'],
                    ['4', '5', '6'],
                    ['7', '8', '9'],
                  ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (final digit in row) ...[
                            _keypadButton(digit),
                            const SizedBox(width: 24),
                          ],
                        ],
                      ),
                    ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _circleAction(
                        icon: Icons.fingerprint,
                        tooltip: 'Authenticate with Biometrics',
                        color: FbiColors.accentCyan,
                        onClick: _canUseBiometrics
                            ? () => widget.onFingerprint?.call()
                            : null,
                      ),
                      const SizedBox(width: 24),
                      _keypadButton('0'),
                      const SizedBox(width: 24),
                      _circleAction(
                        icon: Icons.backspace,
                        tooltip: 'Delete digit',
                        color: FbiColors.textSecondary,
                        onClick: _busy ? null : _handleBackspace,
                      ),
                    ],
                  ),
                ],
              ),

              if (_canUseBiometrics)
                TacticalButton(
                  text: 'BIOMETRIC AUTHENTICATION',
                  icon: Icons.fingerprint,
                  isPrimary: false,
                  expand: true,
                  onClick: () => widget.onFingerprint?.call(),
                )
              else
                const SizedBox(height: 48),
            ],
          ),
        ),
      ),
    );
  }
}
