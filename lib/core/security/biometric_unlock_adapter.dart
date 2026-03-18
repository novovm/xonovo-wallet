import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

abstract class BiometricUnlockAdapter {
  Future<bool> canAuthenticate();

  Future<bool> authenticate({required String reason});
}

class LocalAuthBiometricUnlockAdapter implements BiometricUnlockAdapter {
  LocalAuthBiometricUnlockAdapter({LocalAuthentication? localAuthentication})
    : _localAuthentication = localAuthentication ?? LocalAuthentication();

  final LocalAuthentication _localAuthentication;

  @override
  Future<bool> canAuthenticate() async {
    try {
      final canCheckBiometrics = await _localAuthentication.canCheckBiometrics;
      final isSupported = await _localAuthentication.isDeviceSupported();
      return canCheckBiometrics && isSupported;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> authenticate({required String reason}) async {
    try {
      return await _localAuthentication.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: false,
          useErrorDialogs: true,
        ),
      );
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }
}
