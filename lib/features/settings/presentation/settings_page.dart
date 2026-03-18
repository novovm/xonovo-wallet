import 'dart:async';

import 'package:flutter/material.dart';
import 'package:novovm_wallet_sdk/novovm_wallet_sdk.dart';
import 'package:xonovo_wallet/core/i18n/app_localizations.dart';
import 'package:xonovo_wallet/core/theme/app_theme.dart';
import 'package:xonovo_wallet/core/ui/design_system.dart';

import '../../../core/security/account_signer_binding.dart';
import '../../../core/security/local_security_unlock_vault.dart';
import '../../../core/security/local_signer_vault.dart';
import '../../../core/security/local_wallet_account_vault.dart';
import '../../../core/security/signer_strategy.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.sdk,
    required this.rpcEndpoint,
    required this.onApplyEndpoint,
    required this.signerStrategy,
    required this.onApplySignerStrategy,
    required this.currentLocale,
    required this.onLocaleChanged,
    this.onSecurityStateChanged,
  });

  final NovovmWalletSdk sdk;
  final String rpcEndpoint;
  final ValueChanged<String> onApplyEndpoint;
  final SignerStrategy signerStrategy;
  final ValueChanged<SignerStrategy> onApplySignerStrategy;
  final Locale? currentLocale;
  final ValueChanged<Locale?> onLocaleChanged;
  final VoidCallback? onSecurityStateChanged;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late Future<SdkHealth> _healthFuture;
  late TextEditingController _endpointController;
  late TextEditingController _secretController;
  late TextEditingController _keyIdController;
  late TextEditingController _unlockPinController;
  late TextEditingController _lockAttemptsController;
  late TextEditingController _lockMinutesController;
  late String _selectedAlgorithm;
  final LocalSignerVault _signerVault = LocalSignerVault();
  final LocalWalletAccountVault _accountVault = LocalWalletAccountVault();
  final LocalSecurityUnlockVault _unlockVault = LocalSecurityUnlockVault();
  bool _hasSignerSecret = false;
  bool _signerBusy = false;
  bool _bindingBusy = false;
  bool _unlockBusy = false;
  late SignerStrategy _selectedStrategy;
  WalletAccountProfile? _accountProfile;
  SecurityUnlockState _unlockState = const SecurityUnlockState(
    protectionEnabled: false,
    hasPin: false,
    unlocked: true,
    biometricPreferred: false,
    failedAttempts: 0,
    maxFailedAttempts: LocalSecurityUnlockVault.defaultMaxFailedAttempts,
    lockDuration: LocalSecurityUnlockVault.defaultLockDuration,
    temporarilyLocked: false,
  );
  String _storedSignerKeyId = LocalSignerVault.defaultKeyId;
  String _bindingStatusText = 'text_detecting';
  String _bindingHintText = '';
  String _expectedBindingKeyId = '';
  static const List<String> _supportedAlgorithms = <String>[
    'secp256k1',
    'ed25519',
    'mldsa',
    'ring',
  ];
  static const String _aoemRequiredAlgorithm = 'mldsa';

  @override
  void initState() {
    super.initState();
    _healthFuture = widget.sdk.healthCheck();
    _endpointController = TextEditingController(text: widget.rpcEndpoint);
    _secretController = TextEditingController();
    _keyIdController = TextEditingController(
      text: LocalSignerVault.defaultKeyId,
    );
    _unlockPinController = TextEditingController();
    _lockAttemptsController = TextEditingController(
      text: LocalSecurityUnlockVault.defaultMaxFailedAttempts.toString(),
    );
    _lockMinutesController = TextEditingController(
      text: LocalSecurityUnlockVault.defaultLockDuration.inMinutes.toString(),
    );
    _selectedAlgorithm = LocalSignerVault.defaultAlgorithm;
    _selectedStrategy = widget.signerStrategy;
    _loadSignerState();
    _loadUnlockState();
  }

  @override
  void didUpdateWidget(covariant SettingsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sdk != widget.sdk) {
      _healthFuture = widget.sdk.healthCheck();
    }
    if (oldWidget.rpcEndpoint != widget.rpcEndpoint &&
        widget.rpcEndpoint != _endpointController.text) {
      _endpointController.text = widget.rpcEndpoint;
    }
    if (oldWidget.signerStrategy != widget.signerStrategy) {
      _selectedStrategy = widget.signerStrategy;
      unawaited(_lockAlgorithmForAoemModeIfNeeded());
    }
    if (oldWidget.currentLocale != widget.currentLocale) {
      unawaited(_loadSignerState());
      unawaited(_loadUnlockState());
    }
  }

  @override
  void dispose() {
    _endpointController.dispose();
    _secretController.dispose();
    _keyIdController.dispose();
    _unlockPinController.dispose();
    _lockAttemptsController.dispose();
    _lockMinutesController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_bindingStatusText == 'text_detecting') {
      _bindingStatusText = AppStrings.of(context).t('text_detecting');
    }
  }

  void _applyEndpoint() {
    widget.onApplyEndpoint(_endpointController.text.trim());
  }

  Future<void> _loadSignerState() async {
    final hasSecret = await _signerVault.hasSignerSecret();
    final keyId = await _signerVault.readKeyId();
    final rawAlgorithm = await _signerVault.readAlgorithm();
    final signerSecret = await _signerVault.readSecretBase64();
    final account = await _accountVault.readAccount();
    final bindingState = _evaluateAccountBindingState(
      account: account,
      signerKeyId: keyId,
      signerSecretB64: signerSecret,
    );
    final normalizedAlgorithm = _normalizeAlgorithmOrDefault(rawAlgorithm);
    final effectiveAlgorithm = _selectedStrategy == SignerStrategy.aoemOnly
        ? _aoemRequiredAlgorithm
        : normalizedAlgorithm;
    if (effectiveAlgorithm != rawAlgorithm.trim().toLowerCase()) {
      await _signerVault.writeAlgorithm(effectiveAlgorithm);
    }
    if (!mounted) {
      return;
    }
    final appStrings = AppStrings.of(context);
    setState(() {
      _hasSignerSecret = hasSecret;
      _keyIdController.text = keyId;
      _storedSignerKeyId = keyId;
      _selectedAlgorithm = effectiveAlgorithm;
      _accountProfile = account;
      _expectedBindingKeyId = bindingState.expectedKeyId ?? '';
      _bindingStatusText = appStrings.t(bindingState.statusTextKey);
      _bindingHintText = bindingState.hintTextKeys
          .map((String key) => appStrings.t(key))
          .join('，');
    });
    widget.onSecurityStateChanged?.call();
  }

  Future<SecurityUnlockState> _loadUnlockState() async {
    final state = await _unlockVault.readState();
    if (!mounted) {
      return state;
    }
    setState(() {
      _unlockState = state;
      _lockAttemptsController.text = state.maxFailedAttempts.toString();
      _lockMinutesController.text = state.lockDuration.inMinutes.toString();
    });
    return state;
  }

  Future<void> _enableUnlockProtection() async {
    if (_unlockBusy) {
      return;
    }
    final appStrings = AppStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final pin = _unlockPinController.text.trim();
    if (pin.length < 4) {
      messenger.showSnackBar(
        SnackBar(content: Text(appStrings.t('settings_toast_pin_min_length'))),
      );
      return;
    }
    setState(() {
      _unlockBusy = true;
    });
    try {
      await _unlockVault.enableWithPin(pin);
      _unlockPinController.clear();
      await _loadUnlockState();
      messenger.showSnackBar(
        SnackBar(
          content: Text(appStrings.t('settings_toast_security_enabled')),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('${appStrings.t('settings_toast_enable_failed')}: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _unlockBusy = false;
        });
      }
    }
  }

  Future<void> _unlockSession() async {
    if (_unlockBusy) {
      return;
    }
    final appStrings = AppStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final pin = _unlockPinController.text.trim();
    if (pin.isEmpty) {
      messenger.showSnackBar(
        SnackBar(content: Text(appStrings.t('settings_toast_enter_pin'))),
      );
      return;
    }
    setState(() {
      _unlockBusy = true;
    });
    try {
      final ok = await _unlockVault.unlockWithPin(pin);
      final state = await _loadUnlockState();
      if (!mounted) {
        return;
      }
      if (ok) {
        _unlockPinController.clear();
        messenger.showSnackBar(
          SnackBar(
            content: Text(appStrings.t('settings_toast_session_unlocked')),
          ),
        );
      } else if (state.temporarilyLocked) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              '${appStrings.t('settings_toast_lock_too_many_failures')}${_formatUnlockExpiry(state.lockedUntil)}',
            ),
          ),
        );
      } else {
        final remaining = state.maxFailedAttempts - state.failedAttempts;
        final safeRemaining = remaining < 0 ? 0 : remaining;
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              '${appStrings.t('settings_toast_pin_wrong')} $safeRemaining${appStrings.t('settings_toast_attempts_left')}',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _unlockBusy = false;
        });
      }
    }
  }

  Future<void> _lockSessionNow() async {
    if (_unlockBusy) {
      return;
    }
    setState(() {
      _unlockBusy = true;
    });
    try {
      await _unlockVault.lockNow();
      await _loadUnlockState();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.of(context).t('settings_toast_session_locked'),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _unlockBusy = false;
        });
      }
    }
  }

  Future<void> _disableUnlockProtection() async {
    if (_unlockBusy) {
      return;
    }
    setState(() {
      _unlockBusy = true;
    });
    try {
      await _unlockVault.disableAndClear();
      _unlockPinController.clear();
      await _loadUnlockState();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.of(context).t('settings_toast_security_disabled'),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _unlockBusy = false;
        });
      }
    }
  }

  Future<void> _toggleBiometricPreferred(bool value) async {
    if (_unlockBusy) {
      return;
    }
    setState(() {
      _unlockBusy = true;
    });
    try {
      await _unlockVault.setBiometricPreferred(value);
      await _loadUnlockState();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            value
                ? AppStrings.of(context).t('settings_toast_biometric_on')
                : AppStrings.of(context).t('settings_toast_biometric_off'),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _unlockBusy = false;
        });
      }
    }
  }

  Future<void> _applyLockPolicy() async {
    if (_unlockBusy) {
      return;
    }
    final appStrings = AppStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final maxAttempts = int.tryParse(_lockAttemptsController.text.trim());
    final lockMinutes = int.tryParse(_lockMinutesController.text.trim());
    if (maxAttempts == null || lockMinutes == null) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            appStrings.t('settings_toast_lock_policy_invalid_input'),
          ),
        ),
      );
      return;
    }
    if (maxAttempts < LocalSecurityUnlockVault.minMaxFailedAttempts ||
        maxAttempts > LocalSecurityUnlockVault.maxMaxFailedAttempts) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${appStrings.t('settings_toast_fail_range_prefix')}${LocalSecurityUnlockVault.minMaxFailedAttempts}-${LocalSecurityUnlockVault.maxMaxFailedAttempts}',
          ),
        ),
      );
      return;
    }
    if (lockMinutes < LocalSecurityUnlockVault.minLockDurationMinutes ||
        lockMinutes > LocalSecurityUnlockVault.maxLockDurationMinutes) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${appStrings.t('settings_toast_lock_range_prefix')}${LocalSecurityUnlockVault.minLockDurationMinutes}-${LocalSecurityUnlockVault.maxLockDurationMinutes} ${appStrings.t('settings_label_minutes')}',
          ),
        ),
      );
      return;
    }
    setState(() {
      _unlockBusy = true;
    });
    try {
      await _unlockVault.setLockPolicy(
        maxFailedAttempts: maxAttempts,
        lockDuration: Duration(minutes: lockMinutes),
      );
      await _loadUnlockState();
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(appStrings.t('settings_toast_lock_policy_updated')),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _unlockBusy = false;
        });
      }
    }
  }

  String _formatUnlockExpiry(DateTime? value) {
    if (value == null) {
      return '-';
    }
    final local = value.toLocal();
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    final ss = local.second.toString().padLeft(2, '0');
    return '$y-$m-$d $hh:$mm:$ss';
  }

  Future<void> _applySignerStrategy(SignerStrategy strategy) async {
    final appStrings = AppStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final algorithm = strategy == SignerStrategy.aoemOnly
        ? _aoemRequiredAlgorithm
        : _selectedAlgorithm;
    final validationError = _validateAlgorithmForStrategy(
      strategy: strategy,
      algorithm: algorithm,
    );
    if (validationError != null) {
      messenger.showSnackBar(SnackBar(content: Text(validationError)));
      return;
    }
    setState(() {
      _selectedStrategy = strategy;
      _selectedAlgorithm = algorithm;
    });
    await _signerVault.writeSignerStrategy(strategy);
    await _signerVault.writeAlgorithm(algorithm);
    widget.onApplySignerStrategy(strategy);
    await _loadSignerState();
    if (!mounted) {
      return;
    }
    if (strategy == SignerStrategy.aoemOnly) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(appStrings.t('settings_toast_aoem_only_enabled')),
        ),
      );
    }
  }

  String? _validateAlgorithmForStrategy({
    required SignerStrategy strategy,
    required String algorithm,
  }) {
    final appStrings = AppStrings.of(context);
    final normalizedAlgorithm = algorithm.trim().toLowerCase();
    if (!_supportedAlgorithms.contains(normalizedAlgorithm)) {
      return '${appStrings.t('settings_error_algorithm_not_support_prefix')}'
          '$algorithm'
          '${appStrings.t('settings_error_algorithm_not_support_suffix')}'
          '${_supportedAlgorithms.join(', ')}';
    }
    if (strategy == SignerStrategy.aoemOnly && normalizedAlgorithm != 'mldsa') {
      return appStrings.t('settings_error_algorithm_aoem_only');
    }
    return null;
  }

  String _normalizeAlgorithmOrDefault(String algorithm) {
    final normalized = algorithm.trim().toLowerCase();
    if (_supportedAlgorithms.contains(normalized)) {
      return normalized;
    }
    return LocalSignerVault.defaultAlgorithm;
  }

  Future<void> _lockAlgorithmForAoemModeIfNeeded() async {
    if (_selectedStrategy != SignerStrategy.aoemOnly ||
        _selectedAlgorithm == _aoemRequiredAlgorithm) {
      return;
    }
    if (mounted) {
      setState(() {
        _selectedAlgorithm = _aoemRequiredAlgorithm;
      });
    } else {
      _selectedAlgorithm = _aoemRequiredAlgorithm;
    }
    await _signerVault.writeAlgorithm(_aoemRequiredAlgorithm);
  }

  Future<void> _applyAlgorithm(String? value) async {
    if (value == null) {
      return;
    }
    final normalized = _normalizeAlgorithmOrDefault(value);
    final validationError = _validateAlgorithmForStrategy(
      strategy: _selectedStrategy,
      algorithm: normalized,
    );
    if (validationError != null) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(validationError)));
      return;
    }
    setState(() {
      _selectedAlgorithm = normalized;
    });
    await _signerVault.writeAlgorithm(normalized);
    await _loadSignerState();
  }

  ({String statusTextKey, List<String> hintTextKeys, String? expectedKeyId})
  _evaluateAccountBindingState({
    required WalletAccountProfile? account,
    required String signerKeyId,
    required String? signerSecretB64,
  }) {
    if (account == null) {
      return (
        statusTextKey: 'wallet_no_account',
        hintTextKeys: <String>['wallet_hint_import_or_create_account'],
        expectedKeyId: null,
      );
    }
    final expectedKeyId = AccountSignerBinding.buildSignerKeyId(
      account.address,
    );
    final expectedSecretB64 = AccountSignerBinding.privateKeyHexToBase64(
      account.privateKeyHex,
    );
    if (signerSecretB64 == null || signerSecretB64.isEmpty) {
      return (
        statusTextKey: 'wallet_status_unbound',
        hintTextKeys: <String>['wallet_hint_signer_secret_missing'],
        expectedKeyId: expectedKeyId,
      );
    }

    final mismatchReason = <String>[];
    if (signerKeyId != expectedKeyId) {
      mismatchReason.add('wallet_mismatch_key_id');
    }
    if (signerSecretB64 != expectedSecretB64) {
      mismatchReason.add('wallet_mismatch_secret');
    }
    if (mismatchReason.isNotEmpty) {
      return (
        statusTextKey: 'wallet_status_unbound',
        hintTextKeys: mismatchReason,
        expectedKeyId: expectedKeyId,
      );
    }

    return (
      statusTextKey: 'wallet_status_bound',
      hintTextKeys: <String>['wallet_msg_account_signer_match'],
      expectedKeyId: expectedKeyId,
    );
  }

  Future<void> _rebindAccountSigner() async {
    if (_bindingBusy) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final appStrings = AppStrings.of(context);
    final account = await _accountVault.readAccount();
    if (account == null) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            appStrings.t('settings_toast_rebind_account_need_account'),
          ),
        ),
      );
      return;
    }

    setState(() {
      _bindingBusy = true;
    });
    try {
      final bindAlgorithm = _selectedStrategy == SignerStrategy.aoemOnly
          ? _aoemRequiredAlgorithm
          : _selectedAlgorithm;
      await AccountSignerBinding.bindAccountToSigner(
        signerVault: _signerVault,
        account: account,
        algorithm: bindAlgorithm,
      );
      await _loadSignerState();
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(content: Text(appStrings.t('wallet_msg_rebind_done'))),
      );
    } catch (e) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text('${appStrings.t('wallet_msg_rebind_failed')}: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _bindingBusy = false;
        });
      }
    }
  }

  Future<void> _saveSignerSecret() async {
    final messenger = ScaffoldMessenger.of(context);
    final appStrings = AppStrings.of(context);
    final secret = _secretController.text.trim();
    if (secret.isEmpty) {
      messenger.showSnackBar(
        SnackBar(content: Text(appStrings.t('settings_toast_secret_required'))),
      );
      return;
    }
    final validationError = _validateAlgorithmForStrategy(
      strategy: _selectedStrategy,
      algorithm: _selectedAlgorithm,
    );
    if (validationError != null) {
      messenger.showSnackBar(SnackBar(content: Text(validationError)));
      return;
    }
    setState(() {
      _signerBusy = true;
    });
    try {
      await _signerVault.setSecretBase64(
        secret,
        keyId: _keyIdController.text.trim(),
        algorithm: _selectedAlgorithm,
      );
      if (!mounted) {
        return;
      }
      _secretController.clear();
      await _loadSignerState();
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(content: Text(appStrings.t('settings_toast_secret_saved'))),
      );
    } catch (e) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${appStrings.t('settings_toast_secret_save_failed')}: $e',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _signerBusy = false;
        });
      }
    }
  }

  Future<void> _generateSignerSecret() async {
    final messenger = ScaffoldMessenger.of(context);
    final appStrings = AppStrings.of(context);
    setState(() {
      _signerBusy = true;
    });
    try {
      await _signerVault.getOrCreateSecretBase64();
      await _loadSignerState();
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(appStrings.t('settings_toast_secret_generated')),
        ),
      );
    } catch (e) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${appStrings.t('settings_toast_secret_generate_failed')}: $e',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _signerBusy = false;
        });
      }
    }
  }

  Future<void> _clearSignerSecret() async {
    final messenger = ScaffoldMessenger.of(context);
    final appStrings = AppStrings.of(context);
    setState(() {
      _signerBusy = true;
    });
    try {
      await _signerVault.clear();
      await _loadSignerState();
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(content: Text(appStrings.t('settings_toast_secret_cleared'))),
      );
    } catch (e) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${appStrings.t('settings_toast_secret_clear_failed')}: $e',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _signerBusy = false;
        });
      }
    }
  }

  Locale? _selectedLocale() {
    if (widget.currentLocale == null) {
      return null;
    }
    return AppStrings.isEn(widget.currentLocale)
        ? const Locale('en', 'US')
        : const Locale('zh', 'CN');
  }

  void _handleLocaleChanged(Locale? value) {
    widget.onLocaleChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    final appStrings = AppStrings.of(context);
    return ListView(
      padding: AppTheme.pagePadding,
      children: <Widget>[
        XonovoSectionHeader(
          title: appStrings.t('settings_title'),
          subtitle: appStrings.t('settings_title_signer'),
          actions: <Widget>[
            Icon(Icons.tune, color: Colors.white.withValues(alpha: 0.95)),
          ],
        ),
        const SizedBox(height: AppTheme.sectionGap),
        XonovoSectionCard(
          title: appStrings.t('settings_title_signer'),
          children: <Widget>[
            DropdownButtonFormField<Locale?>(
              initialValue: _selectedLocale(),
              decoration: InputDecoration(
                labelText: appStrings.t('text_language_title'),
              ),
              items: <DropdownMenuItem<Locale?>>[
                DropdownMenuItem<Locale?>(
                  value: null,
                  child: Text(appStrings.t('text_language_auto')),
                ),
                DropdownMenuItem<Locale?>(
                  value: const Locale('zh', 'CN'),
                  child: Text(appStrings.t('text_language_zh')),
                ),
                DropdownMenuItem<Locale?>(
                  value: const Locale('en', 'US'),
                  child: Text(appStrings.t('text_language_en')),
                ),
              ],
              onChanged: _handleLocaleChanged,
            ),
            const SizedBox(height: AppTheme.sectionGap),
            DropdownButtonFormField<SignerStrategy>(
              initialValue: _selectedStrategy,
              decoration: InputDecoration(
                labelText: appStrings.t('settings_title_signer'),
              ),
              items: SignerStrategy.values
                  .map(
                    (strategy) => DropdownMenuItem<SignerStrategy>(
                      value: strategy,
                      child: Text(strategy.label),
                    ),
                  )
                  .toList(),
              onChanged: (SignerStrategy? value) {
                if (value == null) {
                  return;
                }
                _applySignerStrategy(value);
              },
            ),
            const SizedBox(height: AppTheme.sectionGap),
            Text(
              '${appStrings.t('settings_label_method_channel')}${SdkConfig.methodChannelName}',
            ),
            Text(
              '${appStrings.t('settings_label_local_sdk_root')}${SdkConfig.sdkRoot}',
            ),
            Text(
              '${appStrings.t('settings_label_domain')}${SdkConfig.supportedDomains.join(', ')}',
            ),
            Text(
              '${appStrings.t('settings_label_aoem_ffi_env')}NOVOVM_AOEM_FFI_LITE_PATH',
            ),
            const SizedBox(height: AppTheme.sectionGap),
            TextField(
              controller: _endpointController,
              decoration: InputDecoration(
                labelText: appStrings.t('label_rpc_endpoint'),
                hintText: appStrings.t('settings_hint_default_rpc_endpoint'),
              ),
            ),
            const SizedBox(height: AppTheme.contentGap),
            FilledButton.icon(
              onPressed: _applyEndpoint,
              icon: const Icon(Icons.cloud_done_outlined),
              label: Text(appStrings.t('btn_apply_endpoint')),
            ),
            const SizedBox(height: AppTheme.contentGap),
            Text(appStrings.t('settings_hint_rpc_channel_fallback')),
          ],
        ),
        const SizedBox(height: AppTheme.sectionGap),
        FutureBuilder<SdkHealth>(
          future: _healthFuture,
          builder: (BuildContext context, AsyncSnapshot<SdkHealth> snapshot) {
            final text = snapshot.hasData
                ? (snapshot.data!.available
                      ? appStrings.t('sdk_health_status_normal')
                      : appStrings.t('sdk_health_status_offline'))
                : appStrings.t('wallet_sdk_status_checking');
            return XonovoSectionCard(
              title: appStrings.t('sdk_health_title'),
              children: <Widget>[
                XonovoStatusChip(
                  text: text,
                  color: snapshot.hasData && snapshot.data!.available
                      ? AppTheme.successColor
                      : (!snapshot.hasData
                            ? AppTheme.warningColor
                            : AppTheme.errorColor),
                  icon: snapshot.hasData && snapshot.data!.available
                      ? Icons.cloud_done_outlined
                      : (!snapshot.hasData
                            ? Icons.sync
                            : Icons.cloud_off_outlined),
                ),
                const SizedBox(height: AppTheme.contentGap),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  subtitle: Text(text),
                  trailing: IconButton(
                    icon: const Icon(Icons.refresh),
                    onPressed: () {
                      setState(() {
                        _healthFuture = widget.sdk.healthCheck();
                      });
                    },
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: AppTheme.sectionGap),
        XonovoSectionCard(
          title: appStrings.t('settings_title_signer'),
          children: <Widget>[
            XonovoStatusChip(
              text: _hasSignerSecret
                  ? appStrings.t('settings_label_secret_configured')
                  : appStrings.t('settings_label_secret_not_configured'),
              color: _hasSignerSecret
                  ? AppTheme.successColor
                  : AppTheme.warningColor,
              icon: _hasSignerSecret
                  ? Icons.key_outlined
                  : Icons.key_off_outlined,
            ),
            const SizedBox(height: AppTheme.contentGap),
            TextField(
              controller: _keyIdController,
              decoration: InputDecoration(
                labelText: appStrings.t('settings_key_id'),
              ),
            ),
            const SizedBox(height: AppTheme.contentGap),
            DropdownButtonFormField<String>(
              key: const ValueKey('settings_algorithm_dropdown'),
              initialValue: _selectedAlgorithm,
              decoration: InputDecoration(
                labelText: _selectedStrategy == SignerStrategy.aoemOnly
                    ? appStrings.t('settings_aoem_algorithm_label')
                    : appStrings.t('label_algorithm'),
              ),
              items: _supportedAlgorithms
                  .map(
                    (algorithm) => DropdownMenuItem<String>(
                      value: algorithm,
                      child: Text(algorithm),
                    ),
                  )
                  .toList(),
              onChanged: _selectedStrategy == SignerStrategy.aoemOnly
                  ? null
                  : _applyAlgorithm,
            ),
            const SizedBox(height: AppTheme.contentGap),
            if (_selectedStrategy == SignerStrategy.aoemOnly)
              Text(
                appStrings.t('settings_algorithm_locked'),
                style: TextStyle(color: AppTheme.warningColor),
              )
            else ...<Widget>[Text(appStrings.t('settings_algorithm_allowed'))],
            if (_selectedStrategy == SignerStrategy.aoemOnly)
              Text(
                appStrings.t('settings_hint_aoem_priority'),
                style: TextStyle(color: AppTheme.warningColor),
              ),
            const SizedBox(height: AppTheme.contentGap),
            TextField(
              controller: _secretController,
              obscureText: true,
              decoration: InputDecoration(
                labelText: appStrings.t('field_secret'),
                hintText: appStrings.t('settings_hint_secret_not_echo'),
              ),
            ),
            const SizedBox(height: AppTheme.contentGap),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                FilledButton.icon(
                  onPressed: _signerBusy ? null : _saveSignerSecret,
                  icon: const Icon(Icons.save_outlined),
                  label: Text(appStrings.t('btn_save_secret')),
                ),
                FilledButton.tonalIcon(
                  onPressed: _signerBusy ? null : _generateSignerSecret,
                  icon: const Icon(Icons.auto_fix_high_outlined),
                  label: Text(appStrings.t('btn_generate_private_key')),
                ),
                OutlinedButton.icon(
                  onPressed: _signerBusy ? null : _clearSignerSecret,
                  icon: const Icon(Icons.delete_outline),
                  label: Text(appStrings.t('btn_clear_secret')),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: AppTheme.sectionGap),
        XonovoSectionCard(
          title: appStrings.t('card_binding_reminder_title'),
          children: <Widget>[
            XonovoStatusChip(
              text: _bindingStatusText,
              color: _accountProfile == null
                  ? AppTheme.warningColor
                  : (_bindingHintText.isEmpty
                        ? AppTheme.successColor
                        : AppTheme.warningColor),
              icon: _accountProfile == null || _bindingHintText.isNotEmpty
                  ? Icons.warning_amber_outlined
                  : Icons.verified_outlined,
            ),
            const SizedBox(height: AppTheme.contentGap),
            if (_accountProfile == null)
              Text(appStrings.t('wallet_no_account'))
            else ...<Widget>[
              Text(
                '${appStrings.t('wallet_label_account_address')}${_accountProfile!.address}',
              ),
              if (_expectedBindingKeyId.isNotEmpty)
                Text(
                  '${appStrings.t('label_binding_expected_key_id')}: $_expectedBindingKeyId',
                ),
            ],
            Text(
              '${appStrings.t('label_binding_current_key_id')}: $_storedSignerKeyId',
            ),
            const SizedBox(height: AppTheme.contentGap),
            Text(
              '${appStrings.t('label_binding_status')}: $_bindingStatusText',
            ),
            if (_bindingHintText.isNotEmpty)
              Text(
                '${appStrings.t('label_binding_explain')}: $_bindingHintText',
              ),
            const SizedBox(height: AppTheme.contentGap),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                FilledButton.tonalIcon(
                  onPressed: _bindingBusy ? null : _rebindAccountSigner,
                  icon: const Icon(Icons.link_outlined),
                  label: Text(appStrings.t('btn_rebind_account')),
                ),
                OutlinedButton.icon(
                  onPressed: _bindingBusy ? null : _loadSignerState,
                  icon: const Icon(Icons.refresh),
                  label: Text(appStrings.t('settings_btn_refresh_binding')),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: AppTheme.sectionGap),
        XonovoSectionCard(
          title: appStrings.t('settings_title_security'),
          children: <Widget>[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                XonovoStatusChip(
                  text: _unlockState.protectionEnabled
                      ? appStrings.t('text_security_enabled')
                      : appStrings.t('text_security_disabled'),
                  color: _unlockState.protectionEnabled
                      ? AppTheme.successColor
                      : AppTheme.warningColor,
                  icon: _unlockState.protectionEnabled
                      ? Icons.shield_outlined
                      : Icons.shield_outlined,
                ),
                XonovoStatusChip(
                  text: _unlockState.unlocked
                      ? appStrings.t('text_session_unlocked')
                      : appStrings.t('text_session_locked'),
                  color: _unlockState.unlocked
                      ? AppTheme.successColor
                      : AppTheme.errorColor,
                  icon: _unlockState.unlocked
                      ? Icons.lock_open_outlined
                      : Icons.lock_clock_outlined,
                ),
              ],
            ),
            Text(
              '${appStrings.t('text_pin_status')}${_unlockState.hasPin ? appStrings.t('text_yes') : appStrings.t('text_no')}',
            ),
            Text(
              '${appStrings.t('settings_label_fail_count')}${_unlockState.failedAttempts}/${_unlockState.maxFailedAttempts}',
            ),
            Text(
              '${appStrings.t('settings_label_lock_policy')}${_unlockState.maxFailedAttempts} ${appStrings.t('settings_label_times')} / ${_unlockState.lockDuration.inMinutes} ${appStrings.t('settings_label_minutes')}',
            ),
            if (_unlockState.temporarilyLocked)
              Text(
                '${appStrings.t('settings_label_temporarily_locked_until')}${_formatUnlockExpiry(_unlockState.lockedUntil)}',
                style: const TextStyle(color: AppTheme.errorColor),
              ),
            if (_unlockState.protectionEnabled)
              Text(
                '${appStrings.t('settings_label_session_valid_until')}${_formatUnlockExpiry(_unlockState.unlockExpiresAt)}',
              ),
            const SizedBox(height: AppTheme.contentGap),
            TextField(
              controller: _unlockPinController,
              obscureText: true,
              decoration: InputDecoration(
                labelText: appStrings.t('settings_label_operation_pin'),
              ),
            ),
            const SizedBox(height: AppTheme.contentGap),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.tonalIcon(
                onPressed: _unlockBusy ? null : _applyLockPolicy,
                icon: const Icon(Icons.tune_outlined),
                label: Text(appStrings.t('btn_apply_lock_policy')),
              ),
            ),
            const SizedBox(height: AppTheme.contentGap),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _unlockState.biometricPreferred,
              onChanged:
                  (!_unlockState.protectionEnabled ||
                      !_unlockState.hasPin ||
                      _unlockBusy)
                  ? null
                  : _toggleBiometricPreferred,
              title: Text(appStrings.t('settings_biometric_preference')),
              subtitle: Text(appStrings.t('text_biometric_hint')),
            ),
            const SizedBox(height: AppTheme.contentGap),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                FilledButton.icon(
                  onPressed: _unlockBusy ? null : _enableUnlockProtection,
                  icon: const Icon(Icons.lock_outline),
                  label: Text(appStrings.t('btn_set_unlock')),
                ),
                FilledButton.tonalIcon(
                  onPressed: (_unlockBusy || _unlockState.temporarilyLocked)
                      ? null
                      : _unlockSession,
                  icon: const Icon(Icons.lock_open_outlined),
                  label: Text(appStrings.t('btn_unlock')),
                ),
                OutlinedButton.icon(
                  onPressed: _unlockBusy ? null : _lockSessionNow,
                  icon: const Icon(Icons.lock_clock_outlined),
                  label: Text(appStrings.t('btn_lock_now')),
                ),
                OutlinedButton.icon(
                  onPressed: _unlockBusy ? null : _disableUnlockProtection,
                  icon: const Icon(Icons.delete_outline),
                  label: Text(appStrings.t('btn_disable_unlock')),
                ),
              ],
            ),
            const SizedBox(height: AppTheme.contentGap),
            Text(
              appStrings.t('text_security_hint'),
              style: TextStyle(color: AppTheme.warningColor),
            ),
          ],
        ),
        const SizedBox(height: AppTheme.sectionGap),
        XonovoSectionCard(
          title: appStrings.t('wallet_next_step_title'),
          children: <Widget>[
            SizedBox(height: AppTheme.contentGap),
            Text(appStrings.t('settings_next_steps_1')),
            Text(appStrings.t('settings_next_steps_2')),
            Text(appStrings.t('settings_next_steps_3')),
          ],
        ),
      ],
    );
  }
}
