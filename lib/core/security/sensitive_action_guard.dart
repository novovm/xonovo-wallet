import 'package:flutter/material.dart';

import '../../core/i18n/app_localizations.dart';
import 'biometric_unlock_adapter.dart';
import 'local_security_unlock_vault.dart';

class SensitiveActionGuard {
  static final BiometricUnlockAdapter _defaultBiometricAdapter =
      LocalAuthBiometricUnlockAdapter();

  static Future<bool> ensureUnlocked({
    required BuildContext context,
    required LocalSecurityUnlockVault unlockVault,
    required String actionLabel,
    Duration unlockDuration = LocalSecurityUnlockVault.defaultUnlockDuration,
    BiometricUnlockAdapter? biometricAdapter,
  }) async {
    final appStrings = AppStrings.of(context);
    final state = await unlockVault.readState();
    if (!state.protectionEnabled) {
      return true;
    }
    if (state.unlocked) {
      return true;
    }
    if (state.temporarilyLocked) {
      if (context.mounted) {
        final until = _formatDateTime(appStrings, state.lockedUntil);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${appStrings.t('settings_toast_lock_too_many_failures')}$until',
            ),
          ),
        );
      }
      return false;
    }
    if (!context.mounted) {
      return false;
    }
    final adapter = biometricAdapter ?? _defaultBiometricAdapter;
    if (state.biometricPreferred) {
      final canAuthenticate = await adapter.canAuthenticate();
      if (canAuthenticate) {
        final biometricOk = await adapter.authenticate(
          reason:
              '$actionLabel ${appStrings.t('wallet_action_biometric_confirmation')}',
        );
        if (biometricOk) {
          await unlockVault.grantSessionUnlock(duration: unlockDuration);
          return true;
        }
      }
    }
    if (!context.mounted) {
      return false;
    }
    final pin = await _showPinDialog(
      context: context,
      actionLabel: actionLabel,
    );
    if (pin == null) {
      return false;
    }
    final unlocked = await unlockVault.unlockWithPin(
      pin,
      duration: unlockDuration,
    );
    if (!context.mounted) {
      return unlocked;
    }
    if (!unlocked) {
      final latestState = await unlockVault.readState();
      if (!context.mounted) {
        return unlocked;
      }
      if (latestState.temporarilyLocked) {
        final until = _formatDateTime(appStrings, latestState.lockedUntil);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${appStrings.t('settings_toast_lock_too_many_failures')}$until',
            ),
          ),
        );
      } else {
        final remaining =
            latestState.maxFailedAttempts - latestState.failedAttempts;
        final safeRemaining = remaining < 0 ? 0 : remaining;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${appStrings.t('settings_toast_pin_wrong')} $safeRemaining${appStrings.t('settings_toast_attempts_left')}',
            ),
          ),
        );
      }
    }
    return unlocked;
  }

  static Future<String?> _showPinDialog({
    required BuildContext context,
    required String actionLabel,
  }) async {
    final controller = TextEditingController();
    final appStrings = AppStrings.of(context);
    try {
      return await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext context) {
          return AlertDialog(
            title: Text(
              '$actionLabel ${appStrings.t('wallet_action_unlock_required')}',
            ),
            content: TextField(
              controller: controller,
              obscureText: true,
              decoration: InputDecoration(
                labelText: appStrings.t('settings_label_operation_pin'),
                border: OutlineInputBorder(),
              ),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(appStrings.t('btn_cancel')),
              ),
              FilledButton(
                onPressed: () =>
                    Navigator.of(context).pop(controller.text.trim()),
                child: Text(appStrings.t('wallet_btn_set_unlock')),
              ),
            ],
          );
        },
      );
    } finally {
      controller.dispose();
    }
  }

  static String _formatDateTime(AppStrings appStrings, DateTime? value) {
    if (value == null) {
      return appStrings.t('text_not_available');
    }
    final local = value.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    final ss = local.second.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }
}
