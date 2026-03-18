import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecurityUnlockState {
  const SecurityUnlockState({
    required this.protectionEnabled,
    required this.hasPin,
    required this.unlocked,
    required this.biometricPreferred,
    required this.failedAttempts,
    required this.maxFailedAttempts,
    required this.lockDuration,
    required this.temporarilyLocked,
    this.unlockExpiresAt,
    this.lockedUntil,
  });

  final bool protectionEnabled;
  final bool hasPin;
  final bool unlocked;
  final bool biometricPreferred;
  final int failedAttempts;
  final int maxFailedAttempts;
  final Duration lockDuration;
  final bool temporarilyLocked;
  final DateTime? unlockExpiresAt;
  final DateTime? lockedUntil;
}

class LocalSecurityUnlockVault {
  LocalSecurityUnlockVault({
    FlutterSecureStorage? storage,
    DateTime Function()? now,
  }) : _storage = storage ?? const FlutterSecureStorage(),
       _now = now ?? DateTime.now;

  static const Duration defaultUnlockDuration = Duration(minutes: 10);
  static const Duration defaultLockDuration = Duration(minutes: 5);
  static const int defaultMaxFailedAttempts = 5;
  static const int minMaxFailedAttempts = 2;
  static const int maxMaxFailedAttempts = 10;
  static const int minLockDurationMinutes = 1;
  static const int maxLockDurationMinutes = 60;

  static const String _enabledKey = 'wallet.security.unlock.enabled';
  static const String _pinHashKey = 'wallet.security.unlock.pin_hash';
  static const String _expiresAtKey = 'wallet.security.unlock.expires_at';
  static const String _biometricPreferredKey =
      'wallet.security.unlock.biometric_preferred';
  static const String _failedAttemptsKey =
      'wallet.security.unlock.failed_attempts';
  static const String _lockUntilKey = 'wallet.security.unlock.lock_until';
  static const String _maxFailedAttemptsKey =
      'wallet.security.unlock.max_failed_attempts';
  static const String _lockDurationSecondsKey =
      'wallet.security.unlock.lock_duration_seconds';

  final FlutterSecureStorage _storage;
  final DateTime Function() _now;

  Future<SecurityUnlockState> readState() async {
    await _clearTemporaryLockIfExpired();
    final enabled = await _readBool(_enabledKey, defaultValue: false);
    final pinHash = (await _storage.read(key: _pinHashKey))?.trim() ?? '';
    final hasPin = pinHash.isNotEmpty;
    final maxFailedAttempts = await _readConfiguredMaxFailedAttempts();
    final lockDuration = await _readConfiguredLockDuration();
    final biometricPreferred = await _readBool(
      _biometricPreferredKey,
      defaultValue: false,
    );
    final expiresAt = _readDateTime(await _storage.read(key: _expiresAtKey));
    final failedAttempts = await _readInt(_failedAttemptsKey, defaultValue: 0);
    final lockedUntil = _readDateTime(await _storage.read(key: _lockUntilKey));
    final temporarilyLocked = _isNotExpired(lockedUntil);
    final unlocked =
        !enabled || (!temporarilyLocked && _isNotExpired(expiresAt));
    return SecurityUnlockState(
      protectionEnabled: enabled,
      hasPin: hasPin,
      unlocked: unlocked,
      biometricPreferred: biometricPreferred,
      failedAttempts: failedAttempts,
      maxFailedAttempts: maxFailedAttempts,
      lockDuration: lockDuration,
      temporarilyLocked: temporarilyLocked,
      unlockExpiresAt: expiresAt,
      lockedUntil: lockedUntil,
    );
  }

  Future<void> enableWithPin(String pin) async {
    final normalizedPin = pin.trim();
    if (normalizedPin.length < 4) {
      throw ArgumentError.value(pin, 'pin', 'pin length must be >= 4');
    }
    await _storage.write(key: _pinHashKey, value: _hashPin(normalizedPin));
    await _storage.write(key: _enabledKey, value: 'true');
    await _storage.write(key: _failedAttemptsKey, value: '0');
    await _storage.delete(key: _lockUntilKey);
    await lockNow();
  }

  Future<bool> unlockWithPin(
    String pin, {
    Duration duration = defaultUnlockDuration,
    int? maxFailedAttempts,
    Duration? lockDuration,
  }) async {
    await _clearTemporaryLockIfExpired();
    final enabled = await _readBool(_enabledKey, defaultValue: false);
    if (!enabled) {
      return true;
    }
    final effectiveMaxFailedAttempts = maxFailedAttempts == null
        ? await _readConfiguredMaxFailedAttempts()
        : _normalizeMaxFailedAttempts(maxFailedAttempts);
    final effectiveLockDuration = lockDuration == null
        ? await _readConfiguredLockDuration()
        : _normalizeLockDuration(lockDuration);
    if (await _isTemporarilyLockedNow()) {
      return false;
    }
    final expectedHash = (await _storage.read(key: _pinHashKey))?.trim() ?? '';
    if (expectedHash.isEmpty) {
      return false;
    }
    final actualHash = _hashPin(pin.trim());
    if (actualHash != expectedHash) {
      await _registerFailedAttempt(
        maxFailedAttempts: effectiveMaxFailedAttempts,
        lockDuration: effectiveLockDuration,
      );
      return false;
    }
    await grantSessionUnlock(duration: duration);
    return true;
  }

  Future<void> grantSessionUnlock({
    Duration duration = defaultUnlockDuration,
  }) async {
    final expiresAt = _now().toUtc().add(duration);
    await _storage.delete(key: _lockUntilKey);
    await _storage.write(key: _failedAttemptsKey, value: '0');
    await _storage.write(
      key: _expiresAtKey,
      value: expiresAt.toIso8601String(),
    );
  }

  Future<void> lockNow() async {
    await _storage.delete(key: _expiresAtKey);
  }

  Future<void> disableAndClear() async {
    await _storage.delete(key: _enabledKey);
    await _storage.delete(key: _pinHashKey);
    await _storage.delete(key: _expiresAtKey);
    await _storage.delete(key: _biometricPreferredKey);
    await _storage.delete(key: _failedAttemptsKey);
    await _storage.delete(key: _lockUntilKey);
    await _storage.delete(key: _maxFailedAttemptsKey);
    await _storage.delete(key: _lockDurationSecondsKey);
  }

  Future<bool> isUnlocked() async {
    final state = await readState();
    return state.unlocked;
  }

  Future<void> setBiometricPreferred(bool value) async {
    await _storage.write(key: _biometricPreferredKey, value: value.toString());
  }

  Future<void> setLockPolicy({
    required int maxFailedAttempts,
    required Duration lockDuration,
  }) async {
    final normalizedAttempts = _normalizeMaxFailedAttempts(maxFailedAttempts);
    final normalizedLockDuration = _normalizeLockDuration(lockDuration);
    await _storage.write(
      key: _maxFailedAttemptsKey,
      value: normalizedAttempts.toString(),
    );
    await _storage.write(
      key: _lockDurationSecondsKey,
      value: normalizedLockDuration.inSeconds.toString(),
    );
  }

  Future<void> _registerFailedAttempt({
    required int maxFailedAttempts,
    required Duration lockDuration,
  }) async {
    final current = await _readInt(_failedAttemptsKey, defaultValue: 0);
    final next = current + 1;
    if (next >= maxFailedAttempts) {
      final lockUntil = _now().toUtc().add(lockDuration);
      await _storage.write(
        key: _failedAttemptsKey,
        value: maxFailedAttempts.toString(),
      );
      await _storage.write(
        key: _lockUntilKey,
        value: lockUntil.toIso8601String(),
      );
      await _storage.delete(key: _expiresAtKey);
      return;
    }
    await _storage.write(key: _failedAttemptsKey, value: next.toString());
  }

  Future<void> _clearTemporaryLockIfExpired() async {
    final lockedUntil = _readDateTime(await _storage.read(key: _lockUntilKey));
    if (lockedUntil == null) {
      return;
    }
    if (_isNotExpired(lockedUntil)) {
      return;
    }
    await _storage.delete(key: _lockUntilKey);
    await _storage.write(key: _failedAttemptsKey, value: '0');
  }

  Future<bool> _isTemporarilyLockedNow() async {
    final lockedUntil = _readDateTime(await _storage.read(key: _lockUntilKey));
    return _isNotExpired(lockedUntil);
  }

  Future<bool> _readBool(String key, {required bool defaultValue}) async {
    final raw = (await _storage.read(key: key))?.trim().toLowerCase();
    if (raw == null || raw.isEmpty) {
      return defaultValue;
    }
    if (raw == 'true' || raw == '1') {
      return true;
    }
    if (raw == 'false' || raw == '0') {
      return false;
    }
    return defaultValue;
  }

  Future<int> _readInt(String key, {required int defaultValue}) async {
    final raw = (await _storage.read(key: key))?.trim();
    if (raw == null || raw.isEmpty) {
      return defaultValue;
    }
    return int.tryParse(raw) ?? defaultValue;
  }

  Future<int> _readConfiguredMaxFailedAttempts() async {
    final raw = await _readInt(
      _maxFailedAttemptsKey,
      defaultValue: defaultMaxFailedAttempts,
    );
    return _normalizeMaxFailedAttempts(raw);
  }

  Future<Duration> _readConfiguredLockDuration() async {
    final rawSeconds = await _readInt(
      _lockDurationSecondsKey,
      defaultValue: defaultLockDuration.inSeconds,
    );
    return _normalizeLockDuration(Duration(seconds: rawSeconds));
  }

  DateTime? _readDateTime(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    return DateTime.tryParse(raw.trim());
  }

  bool _isNotExpired(DateTime? expiresAt) {
    if (expiresAt == null) {
      return false;
    }
    return expiresAt.isAfter(_now().toUtc());
  }

  String _hashPin(String pin) {
    final bytes = utf8.encode(pin);
    const int offsetBasis = 0xcbf29ce484222325;
    const int fnvPrime = 0x100000001b3;
    const int mask = 0xffffffffffffffff;
    var hash = offsetBasis;
    for (final byte in bytes) {
      hash ^= byte;
      hash = (hash * fnvPrime) & mask;
    }
    return hash.toRadixString(16).padLeft(16, '0');
  }

  int _normalizeMaxFailedAttempts(int value) {
    if (value < minMaxFailedAttempts) {
      return minMaxFailedAttempts;
    }
    if (value > maxMaxFailedAttempts) {
      return maxMaxFailedAttempts;
    }
    return value;
  }

  Duration _normalizeLockDuration(Duration value) {
    final minutes = value.inMinutes;
    if (minutes < minLockDurationMinutes) {
      return const Duration(minutes: minLockDurationMinutes);
    }
    if (minutes > maxLockDurationMinutes) {
      return const Duration(minutes: maxLockDurationMinutes);
    }
    return Duration(minutes: minutes);
  }
}
