import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xonovo_wallet/core/security/local_security_unlock_vault.dart';

void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
  });

  test('default state is unlocked when protection disabled', () async {
    final vault = LocalSecurityUnlockVault();
    final state = await vault.readState();

    expect(state.protectionEnabled, isFalse);
    expect(state.hasPin, isFalse);
    expect(state.unlocked, isTrue);
    expect(state.biometricPreferred, isFalse);
    expect(state.failedAttempts, 0);
    expect(
      state.maxFailedAttempts,
      LocalSecurityUnlockVault.defaultMaxFailedAttempts,
    );
    expect(state.lockDuration, LocalSecurityUnlockVault.defaultLockDuration);
    expect(state.temporarilyLocked, isFalse);
    expect(state.unlockExpiresAt, isNull);
  });

  test('enable pin keeps session locked until unlock', () async {
    final vault = LocalSecurityUnlockVault();

    await vault.enableWithPin('1234');
    final enabled = await vault.readState();

    expect(enabled.protectionEnabled, isTrue);
    expect(enabled.hasPin, isTrue);
    expect(enabled.unlocked, isFalse);

    final wrong = await vault.unlockWithPin('9999');
    expect(wrong, isFalse);
    final failedOnce = await vault.readState();
    expect(failedOnce.unlocked, isFalse);
    expect(failedOnce.failedAttempts, 1);
    expect(failedOnce.temporarilyLocked, isFalse);

    final ok = await vault.unlockWithPin('1234');
    expect(ok, isTrue);
    expect((await vault.readState()).unlocked, isTrue);
  });

  test('unlock expires and lockNow clears unlock state', () async {
    var now = DateTime.utc(2026, 3, 18, 10, 0, 0);
    final vault = LocalSecurityUnlockVault(now: () => now);

    await vault.enableWithPin('5678');
    await vault.unlockWithPin('5678', duration: const Duration(minutes: 5));
    expect((await vault.readState()).unlocked, isTrue);

    now = now.add(const Duration(minutes: 6));
    expect((await vault.readState()).unlocked, isFalse);

    await vault.unlockWithPin('5678', duration: const Duration(minutes: 5));
    expect((await vault.readState()).unlocked, isTrue);
    await vault.lockNow();
    expect((await vault.readState()).unlocked, isFalse);
  });

  test('consecutive failures trigger temporary lockout', () async {
    var now = DateTime.utc(2026, 3, 18, 10, 0, 0);
    final vault = LocalSecurityUnlockVault(now: () => now);
    await vault.enableWithPin('7788');
    await vault.setLockPolicy(
      maxFailedAttempts: 3,
      lockDuration: const Duration(minutes: 5),
    );

    for (var i = 0; i < 3; i++) {
      final ok = await vault.unlockWithPin('bad-pin');
      expect(ok, isFalse);
    }

    final locked = await vault.readState();
    expect(locked.temporarilyLocked, isTrue);
    expect(locked.failedAttempts, 3);
    expect(locked.lockedUntil, isNotNull);

    final blocked = await vault.unlockWithPin('7788');
    expect(blocked, isFalse);

    now = now.add(const Duration(minutes: 6));
    final recovered = await vault.unlockWithPin('7788');
    expect(recovered, isTrue);
    final state = await vault.readState();
    expect(state.temporarilyLocked, isFalse);
    expect(state.failedAttempts, 0);
    expect(state.unlocked, isTrue);
  });

  test('grantSessionUnlock and biometric preference are persisted', () async {
    var now = DateTime.utc(2026, 3, 18, 10, 0, 0);
    final vault = LocalSecurityUnlockVault(now: () => now);

    await vault.enableWithPin('5566');
    await vault.setBiometricPreferred(true);
    await vault.grantSessionUnlock(duration: const Duration(minutes: 3));
    final unlockedState = await vault.readState();
    expect(unlockedState.unlocked, isTrue);
    expect(unlockedState.biometricPreferred, isTrue);

    now = now.add(const Duration(minutes: 4));
    final expired = await vault.readState();
    expect(expired.unlocked, isFalse);
    expect(expired.biometricPreferred, isTrue);
  });

  test('setLockPolicy is persisted and normalized', () async {
    final vault = LocalSecurityUnlockVault();
    await vault.enableWithPin('8899');

    await vault.setLockPolicy(
      maxFailedAttempts: 99,
      lockDuration: const Duration(minutes: 200),
    );
    final high = await vault.readState();
    expect(
      high.maxFailedAttempts,
      LocalSecurityUnlockVault.maxMaxFailedAttempts,
    );
    expect(
      high.lockDuration,
      const Duration(minutes: LocalSecurityUnlockVault.maxLockDurationMinutes),
    );

    await vault.setLockPolicy(
      maxFailedAttempts: 1,
      lockDuration: const Duration(seconds: 10),
    );
    final low = await vault.readState();
    expect(
      low.maxFailedAttempts,
      LocalSecurityUnlockVault.minMaxFailedAttempts,
    );
    expect(
      low.lockDuration,
      const Duration(minutes: LocalSecurityUnlockVault.minLockDurationMinutes),
    );
  });

  test('disableAndClear resets protection state', () async {
    final vault = LocalSecurityUnlockVault();
    await vault.enableWithPin('4321');
    await vault.unlockWithPin('4321');
    expect((await vault.readState()).protectionEnabled, isTrue);

    await vault.disableAndClear();
    final state = await vault.readState();
    expect(state.protectionEnabled, isFalse);
    expect(state.hasPin, isFalse);
    expect(state.unlocked, isTrue);
    expect(state.biometricPreferred, isFalse);
    expect(state.failedAttempts, 0);
    expect(state.temporarilyLocked, isFalse);
  });
}
