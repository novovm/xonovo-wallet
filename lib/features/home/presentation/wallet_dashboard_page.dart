import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:novovm_wallet_sdk/novovm_wallet_sdk.dart';
import 'package:xonovo_wallet/core/i18n/app_localizations.dart';
import 'package:xonovo_wallet/core/theme/app_theme.dart';
import 'package:xonovo_wallet/core/ui/design_system.dart';

import '../../../core/security/account_signer_binding.dart';
import '../../../core/security/local_security_unlock_vault.dart';
import '../../../core/security/local_signer_vault.dart';
import '../../../core/security/local_wallet_account_vault.dart';
import '../../../core/security/sensitive_action_guard.dart';
import '../../../core/security/signer_strategy.dart';

class WalletDashboardPage extends StatefulWidget {
  const WalletDashboardPage({
    super.key,
    required this.sdk,
    required this.signerStrategy,
    this.onSecurityStateChanged,
  });

  final NovovmWalletSdk sdk;
  final SignerStrategy signerStrategy;
  final VoidCallback? onSecurityStateChanged;

  @override
  State<WalletDashboardPage> createState() => _WalletDashboardPageState();
}

class _WalletDashboardPageState extends State<WalletDashboardPage> {
  late Future<SdkHealth> _healthFuture;
  late Future<List<String>> _surfaceFuture;

  String _portfolioResult = '';
  String _assetBalanceResult = '';
  String _transferFlowResult = '';
  bool _isTransfering = false;
  bool _accountBusy = false;
  WalletAccountProfile? _accountProfile;
  String _accountBindingStatus = '';
  bool _isAccountBound = true;
  String _accountBindingHint = '';
  String _currentSignerKeyId = LocalSignerVault.defaultKeyId;
  String _expectedSignerKeyId = '';
  final LocalSignerVault _signerVault = LocalSignerVault();
  final LocalWalletAccountVault _accountVault = LocalWalletAccountVault();
  final LocalSecurityUnlockVault _unlockVault = LocalSecurityUnlockVault();

  late TextEditingController _domainController;
  late TextEditingController _chainController;
  late TextEditingController _standardController;
  late TextEditingController _assetController;
  late TextEditingController _fromController;
  late TextEditingController _toController;
  late TextEditingController _amountController;
  late TextEditingController _memoController;
  late TextEditingController _mnemonicController;
  late TextEditingController _privateKeyController;

  @override
  void initState() {
    super.initState();
    _domainController = TextEditingController(text: 'evm_plugin');
    _chainController = TextEditingController(text: '1');
    _standardController = TextEditingController(text: 'native');
    _assetController = TextEditingController(text: 'ETH');
    _fromController = TextEditingController(
      text: '0x2222222222222222222222222222222222222222',
    );
    _toController = TextEditingController(
      text: '0x3333333333333333333333333333333333333333',
    );
    _amountController = TextEditingController(text: '0.001');
    _memoController = TextEditingController();
    _mnemonicController = TextEditingController();
    _privateKeyController = TextEditingController();
    _reload();
  }

  @override
  void didUpdateWidget(covariant WalletDashboardPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sdk != widget.sdk) {
      setState(_reload);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadAccountProfile();
  }

  @override
  void dispose() {
    _domainController.dispose();
    _chainController.dispose();
    _standardController.dispose();
    _assetController.dispose();
    _fromController.dispose();
    _toController.dispose();
    _amountController.dispose();
    _memoController.dispose();
    _mnemonicController.dispose();
    _privateKeyController.dispose();
    super.dispose();
  }

  void _reload() {
    _healthFuture = widget.sdk.healthCheck();
    _surfaceFuture = widget.sdk.getSurfaceMap();
  }

  Future<void> _refresh() async {
    setState(_reload);
    await Future.wait<dynamic>(<Future<dynamic>>[
      _healthFuture,
      _surfaceFuture,
    ]);
  }

  Future<void> _queryPortfolio() async {
    final appStrings = AppStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    try {
      final result = await widget.sdk.walletGetPortfolio(
        walletAddress: _fromController.text.trim(),
        includeDomains: const <String>['novovm_mainnet', 'evm_plugin'],
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _portfolioResult = _prettyJson(result);
      });
      messenger.showSnackBar(
        SnackBar(
          content: Text(appStrings.t('wallet_msg_query_portfolio_success')),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${appStrings.t('wallet_msg_query_failed_prefix')}Portfolio: $e',
          ),
        ),
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _portfolioResult =
            '${appStrings.t('wallet_msg_query_failed_prefix')}$e';
      });
    }
  }

  Future<void> _queryAssetBalance() async {
    final appStrings = AppStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    try {
      final result = await widget.sdk.walletGetAssetBalance(
        domain: _domainController.text.trim(),
        chain: _chainController.text.trim(),
        standard: _standardController.text.trim(),
        assetId: _assetController.text.trim(),
        owner: _fromController.text.trim(),
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _assetBalanceResult = _prettyJson(result);
      });
      messenger.showSnackBar(
        SnackBar(
          content: Text(appStrings.t('wallet_msg_query_asset_balance_success')),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${appStrings.t('wallet_msg_query_failed_prefix')}AssetBalance: $e',
          ),
        ),
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _assetBalanceResult =
            '${appStrings.t('wallet_msg_query_failed_prefix')}$e';
      });
    }
  }

  Future<void> _loadAccountProfile() async {
    final appStrings = AppStrings.of(context);
    final profile = await _accountVault.readAccount();
    final bindingState = await _readAccountBindingState(profile, appStrings);
    if (!mounted) {
      return;
    }
    setState(() {
      _accountProfile = profile;
      _accountBindingStatus = bindingState.statusText;
      _accountBindingHint = bindingState.hintText;
      _isAccountBound = bindingState.isBound;
      _currentSignerKeyId = bindingState.currentSignerKeyId;
      _expectedSignerKeyId = bindingState.expectedSignerKeyId;
      if (profile != null) {
        _fromController.text = profile.address;
      }
    });
    widget.onSecurityStateChanged?.call();
  }

  Future<
    ({
      bool isBound,
      String statusText,
      String hintText,
      String currentSignerKeyId,
      String expectedSignerKeyId,
    })
  >
  _readAccountBindingState(
    WalletAccountProfile? profile,
    AppStrings appStrings,
  ) async {
    final signerKeyId = await _signerVault.readKeyId();
    final signerSecret = await _signerVault.readSecretBase64();
    if (profile == null) {
      return (
        isBound: false,
        statusText: appStrings.t('wallet_no_account'),
        hintText: appStrings.t('wallet_hint_import_or_create_account'),
        currentSignerKeyId: signerKeyId,
        expectedSignerKeyId: '',
      );
    }

    final expectedSignerKeyId = AccountSignerBinding.buildSignerKeyId(
      profile.address,
    );
    final expectedSecret = AccountSignerBinding.privateKeyHexToBase64(
      profile.privateKeyHex,
    );
    if (signerSecret == null || signerSecret.isEmpty) {
      return (
        isBound: false,
        statusText: appStrings.t('wallet_status_unbound'),
        hintText: appStrings.t('wallet_hint_signer_secret_missing'),
        currentSignerKeyId: signerKeyId,
        expectedSignerKeyId: expectedSignerKeyId,
      );
    }

    final mismatchReason = <String>[];
    if (signerKeyId != expectedSignerKeyId) {
      mismatchReason.add(appStrings.t('wallet_mismatch_key_id'));
    }
    if (signerSecret != expectedSecret) {
      mismatchReason.add(appStrings.t('wallet_mismatch_secret'));
    }
    if (mismatchReason.isNotEmpty) {
      return (
        isBound: false,
        statusText: appStrings.t('wallet_status_unbound'),
        hintText: mismatchReason.join('，'),
        currentSignerKeyId: signerKeyId,
        expectedSignerKeyId: expectedSignerKeyId,
      );
    }

    return (
      isBound: true,
      statusText: appStrings.t('wallet_status_bound'),
      hintText: appStrings.t('wallet_hint_account_signer_match'),
      currentSignerKeyId: signerKeyId,
      expectedSignerKeyId: expectedSignerKeyId,
    );
  }

  Future<void> _bindAccountToSigner(WalletAccountProfile profile) async {
    final currentAlgorithm = await _signerVault.readAlgorithm();
    final bindAlgorithm = widget.signerStrategy == SignerStrategy.aoemOnly
        ? 'mldsa'
        : currentAlgorithm;
    await AccountSignerBinding.bindAccountToSigner(
      signerVault: _signerVault,
      account: profile,
      algorithm: bindAlgorithm,
    );
    if (widget.signerStrategy == SignerStrategy.aoemOnly) {
      await _signerVault.writeAlgorithm('mldsa');
    }
  }

  Future<void> _createMnemonicAccount() async {
    if (_accountBusy) {
      return;
    }
    final appStrings = AppStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _accountBusy = true;
    });
    try {
      final profile = await _accountVault.createMnemonicAccount();
      await _bindAccountToSigner(profile);
      if (!mounted) {
        return;
      }
      await _loadAccountProfile();
      _privateKeyController.clear();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${appStrings.t('wallet_msg_account_created')}: ${profile.address}',
          ),
        ),
      );
      if (!mounted || profile.mnemonic == null) {
        return;
      }
      await showDialog<void>(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: Text(appStrings.t('wallet_msg_backup_mnemonic')),
            content: SelectableText(profile.mnemonic!),
            actions: <Widget>[
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(appStrings.t('wallet_btn_backup_done')),
              ),
            ],
          );
        },
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${appStrings.t('wallet_msg_create_account_failed')}: $e',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _accountBusy = false;
        });
      }
    }
  }

  Future<void> _importMnemonicAccount() async {
    if (_accountBusy) {
      return;
    }
    final appStrings = AppStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final mnemonic = _mnemonicController.text.trim();
    if (mnemonic.isEmpty) {
      messenger.showSnackBar(
        SnackBar(content: Text(appStrings.t('wallet_msg_input_mnemonic'))),
      );
      return;
    }
    setState(() {
      _accountBusy = true;
    });
    try {
      final profile = await _accountVault.importMnemonic(mnemonic);
      await _bindAccountToSigner(profile);
      if (!mounted) {
        return;
      }
      await _loadAccountProfile();
      _privateKeyController.clear();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${appStrings.t('wallet_msg_mnemonic_imported')}: ${profile.address}',
          ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${appStrings.t('wallet_msg_mnemonic_import_failed')}: $e',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _accountBusy = false;
        });
      }
    }
  }

  Future<void> _importPrivateKeyAccount() async {
    if (_accountBusy) {
      return;
    }
    final appStrings = AppStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final privateKey = _privateKeyController.text.trim();
    if (privateKey.isEmpty) {
      messenger.showSnackBar(
        SnackBar(content: Text(appStrings.t('wallet_msg_input_private_key'))),
      );
      return;
    }
    setState(() {
      _accountBusy = true;
    });
    try {
      final profile = await _accountVault.importPrivateKey(privateKey);
      await _bindAccountToSigner(profile);
      if (!mounted) {
        return;
      }
      await _loadAccountProfile();
      _mnemonicController.clear();
      _privateKeyController.clear();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${appStrings.t('wallet_msg_private_key_imported')}: ${profile.address}',
          ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${appStrings.t('wallet_msg_private_key_import_failed')}: $e',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _accountBusy = false;
        });
      }
    }
  }

  Future<void> _clearAccount() async {
    if (_accountBusy) {
      return;
    }
    final appStrings = AppStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _accountBusy = true;
    });
    try {
      final previousAddress = _accountProfile?.address;
      await _accountVault.clear();
      await _signerVault.clear();
      _mnemonicController.clear();
      _privateKeyController.clear();
      await _loadAccountProfile();
      if (previousAddress != null && _fromController.text == previousAddress) {
        _fromController.text = '';
      }
      messenger.showSnackBar(
        SnackBar(content: Text(appStrings.t('wallet_msg_clear_account'))),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${appStrings.t('wallet_msg_clear_account_failed')}: $e',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _accountBusy = false;
        });
      }
    }
  }

  Future<void> _runTransferFlow() async {
    if (_isTransfering) {
      return;
    }
    final appStrings = AppStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();

    try {
      final unlocked = await SensitiveActionGuard.ensureUnlocked(
        context: context,
        unlockVault: _unlockVault,
        actionLabel: appStrings.t('wallet_action_transfer_sign'),
      );
      if (!unlocked) {
        if (!mounted) {
          return;
        }
        setState(() {
          _transferFlowResult =
              '${appStrings.t('wallet_msg_cancelled_prefix')}${appStrings.t('wallet_msg_transfer_lock_failed')}';
        });
        messenger.showSnackBar(
          SnackBar(
            content: Text(appStrings.t('wallet_toast_transfer_lock_failed')),
          ),
        );
        return;
      }

      final bindingReady = await _ensureAccountSignerBindingForTransfer();
      if (!bindingReady) {
        if (!mounted) {
          return;
        }
        setState(() {
          _transferFlowResult =
              '${appStrings.t('wallet_msg_cancelled_prefix')}${appStrings.t('wallet_msg_account_signer_unbound')}';
        });
        messenger.showSnackBar(
          SnackBar(
            content: Text(appStrings.t('wallet_msg_rebind_before_transfer')),
          ),
        );
        return;
      }

      final transfer = AssetTransferInput(
        domain: _domainController.text.trim(),
        chain: _chainController.text.trim(),
        standard: _standardController.text.trim(),
        assetId: _assetController.text.trim(),
        from: _fromController.text.trim(),
        to: _toController.text.trim(),
        amount: _amountController.text.trim(),
        memo: _memoController.text.trim().isEmpty
            ? null
            : _memoController.text.trim(),
      );
      final keyId = await _signerVault.readKeyId();
      final algorithm = await _signerVault.readAlgorithm();
      _validateTransferSignerConfig(appStrings, algorithm);
      final confirmed = await _confirmTransferRisk(
        transfer: transfer,
        keyId: keyId,
        algorithm: algorithm,
      );
      if (!confirmed) {
        if (!mounted) {
          return;
        }
        setState(() {
          _transferFlowResult =
              '${appStrings.t('wallet_msg_cancelled_prefix')}${appStrings.t('wallet_msg_cancel_before_sign')}';
        });
        messenger.showSnackBar(
          SnackBar(
            content: Text(appStrings.t('wallet_toast_transfer_cancelled')),
          ),
        );
        return;
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _isTransfering = true;
        _transferFlowResult = appStrings.t('wallet_msg_executing');
      });

      final secretB64 = await _signerVault.getOrCreateSecretBase64();
      final aoemFirstSigner = createTransferSignerFromLocalSecret(
        keyId: keyId,
        algorithm: algorithm,
        chainId: transfer.chain,
        keyDomain: transfer.domain,
        addressHint: transfer.from,
        secret: secretB64,
        secretIsBase64: true,
        preferAoem: widget.signerStrategy != SignerStrategy.localOnly,
        allowLocalFallback: widget.signerStrategy != SignerStrategy.aoemOnly,
      );

      final result = await widget.sdk.walletTransferWithSigner(
        transfer: transfer,
        signer: aoemFirstSigner,
        waitForFinal: (widget.sdk.endpoint ?? '').trim().isNotEmpty,
        pollIntervalMs: 1500,
        maxPolls: 20,
      );

      if (!mounted) {
        return;
      }
      setState(() {
        _transferFlowResult = _prettyJson(<String, dynamic>{
          'built': <String, dynamic>{
            'domain': result.built.domain,
            'chain': result.built.chain,
            'unsignedPayloadPreview': _preview(result.built.unsignedPayload),
            'signIntentId': result.built.signIntentId,
          },
          'sign': <String, dynamic>{
            'signerMode': result.sign.signerMode,
            'signature': result.sign.signature,
            'signMeta': result.sign.signMeta,
          },
          'submit': <String, dynamic>{
            'txHash': result.submit.txHash,
            'status': result.submit.status,
            'domain': result.submit.domain,
            'chain': result.submit.chain,
          },
          'submitStatusSummary': <String, dynamic>{
            'rawStatus': result.submitStatusSummary.rawStatus,
            'canonicalStatus': result.submitStatusSummary.canonicalStatus.name,
            'statusLabel': result.submitStatusSummary.statusLabel,
          },
          'signerStrategy': widget.signerStrategy.label,
          'finalStatus': result.finalStatus == null
              ? null
              : <String, dynamic>{
                  'status': result.finalStatus!.status,
                  'receipt': result.finalStatus!.receipt,
                },
          'finalStatusSummary': result.finalStatusSummary == null
              ? null
              : <String, dynamic>{
                  'rawStatus': result.finalStatusSummary!.rawStatus,
                  'canonicalStatus':
                      result.finalStatusSummary!.canonicalStatus.name,
                  'statusLabel': result.finalStatusSummary!.statusLabel,
                },
        });
      });
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${appStrings.t('wallet_msg_transfer_completed')} ${result.submit.txHash ?? "no_tx_hash"}',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _transferFlowResult =
            '${appStrings.t('wallet_msg_transfer_failed')}: $e';
      });
      messenger.showSnackBar(
        SnackBar(
          content: Text('${appStrings.t('wallet_msg_transfer_failed')}: $e'),
        ),
      );
    } finally {
      if (mounted && _isTransfering) {
        setState(() {
          _isTransfering = false;
        });
      }
    }
  }

  Future<bool> _ensureAccountSignerBindingForTransfer() async {
    final appStrings = AppStrings.of(context);
    final account = _accountProfile ?? await _accountVault.readAccount();
    if (account == null) {
      return true;
    }
    final bindingState = await _readAccountBindingState(account, appStrings);
    if (bindingState.isBound) {
      if (mounted) {
        setState(() {
          _accountBindingStatus = bindingState.statusText;
          _accountBindingHint = bindingState.hintText;
          _isAccountBound = true;
          _currentSignerKeyId = bindingState.currentSignerKeyId;
          _expectedSignerKeyId = bindingState.expectedSignerKeyId;
        });
      }
      return true;
    }
    if (!mounted) {
      return false;
    }
    final shouldRebind = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(appStrings.t('wallet_msg_binding_mismatch_title')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '${appStrings.t('wallet_label_account_address')}${account.address}',
              ),
              Text(
                '${appStrings.t('wallet_label_expected_key_id')}${bindingState.expectedSignerKeyId}',
              ),
              Text(
                '${appStrings.t('wallet_label_current_key_id')}${bindingState.currentSignerKeyId}',
              ),
              const SizedBox(height: 8),
              Text('${appStrings.t('text_reason')}${bindingState.hintText}'),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(appStrings.t('wallet_btn_cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(appStrings.t('wallet_btn_rebind_and_continue')),
            ),
          ],
        );
      },
    );
    if (shouldRebind != true) {
      return false;
    }
    await _bindAccountToSigner(account);
    await _loadAccountProfile();
    return true;
  }

  Future<void> _rebindFromAccountCard() async {
    if (_accountBusy) {
      return;
    }
    final appStrings = AppStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final account = _accountProfile ?? await _accountVault.readAccount();
    if (account == null) {
      messenger.showSnackBar(
        SnackBar(content: Text(appStrings.t('wallet_no_account'))),
      );
      return;
    }
    setState(() {
      _accountBusy = true;
    });
    try {
      await _bindAccountToSigner(account);
      await _loadAccountProfile();
      messenger.showSnackBar(
        SnackBar(content: Text(appStrings.t('wallet_msg_rebind_done'))),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('${appStrings.t('wallet_msg_rebind_failed')}: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _accountBusy = false;
        });
      }
    }
  }

  Future<bool> _confirmTransferRisk({
    required AssetTransferInput transfer,
    required String keyId,
    required String algorithm,
  }) async {
    final appStrings = AppStrings.of(context);
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(appStrings.t('wallet_dialog_transfer_risk_title')),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(appStrings.t('wallet_dialog_transfer_risk_tip')),
                const SizedBox(height: 10),
                Text(
                  '${appStrings.t('wallet_label_domain')}: ${transfer.domain}',
                ),
                Text(
                  '${appStrings.t('wallet_label_chain')}: ${transfer.chain}',
                ),
                Text(
                  '${appStrings.t('wallet_label_asset')}: ${transfer.assetId}',
                ),
                Text(
                  '${appStrings.t('wallet_label_amount')}: ${transfer.amount}',
                ),
                Text('${appStrings.t('wallet_label_from')}: ${transfer.from}'),
                Text('${appStrings.t('wallet_label_to')}: ${transfer.to}'),
                if (transfer.memo != null && transfer.memo!.trim().isNotEmpty)
                  Text(
                    '${appStrings.t('wallet_label_memo')}: ${transfer.memo}',
                  ),
                const Divider(height: 18),
                Text(
                  '${appStrings.t('wallet_label_signer_strategy')}: ${widget.signerStrategy.label}',
                ),
                Text('${appStrings.t('wallet_label_signer_key_id')}: $keyId'),
                Text('${appStrings.t('label_algorithm')}: $algorithm'),
                const SizedBox(height: 8),
                Text(
                  appStrings.t('wallet_dialog_transfer_risk_final'),
                  style: const TextStyle(color: AppTheme.warningColor),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(appStrings.t('wallet_btn_cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(appStrings.t('wallet_btn_sign_and_submit')),
            ),
          ],
        );
      },
    );
    return result == true;
  }

  String _preview(String text) {
    if (text.length <= 44) {
      return text;
    }
    return '${text.substring(0, 20)}...${text.substring(text.length - 20)}';
  }

  String _prettyJson(dynamic value) {
    try {
      return const JsonEncoder.withIndent('  ').convert(value);
    } catch (_) {
      return value.toString();
    }
  }

  Widget _inputField({
    required String label,
    required TextEditingController controller,
    TextInputType? keyboardType,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.contentGap),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        decoration: InputDecoration(labelText: label, isDense: true),
      ),
    );
  }

  Widget _sectionCard(
    BuildContext context, {
    required String title,
    required List<Widget> children,
  }) {
    return XonovoSectionCard(title: title, children: children);
  }

  @override
  Widget build(BuildContext context) {
    final appStrings = AppStrings.of(context);
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: AppTheme.pagePadding,
        children: <Widget>[
          FutureBuilder<SdkHealth>(
            future: _healthFuture,
            builder: (BuildContext context, AsyncSnapshot<SdkHealth> snapshot) {
              if (!snapshot.hasData) {
                return XonovoSectionCard(
                  title: appStrings.t('wallet_sdk_status_checking'),
                  children: <Widget>[
                    ListTile(
                      leading: CircularProgressIndicator(strokeWidth: 2.2),
                      title: Text(appStrings.t('wallet_sdk_status_checking')),
                    ),
                  ],
                );
              }
              final health = snapshot.data!;
              return XonovoSectionCard(
                title: health.available
                    ? appStrings.t('sdk_status_available')
                    : appStrings.t('sdk_status_unavailable'),
                leading: Icon(
                  health.available
                      ? Icons.verified_outlined
                      : Icons.error_outline,
                  color: health.available
                      ? AppTheme.successColor
                      : AppTheme.errorColor,
                ),
                children: <Widget>[
                  XonovoStatusChip(
                    text: health.available
                        ? appStrings.t('sdk_status_available')
                        : appStrings.t('sdk_status_unavailable'),
                    color: health.available
                        ? AppTheme.successColor
                        : AppTheme.errorColor,
                    icon: health.available
                        ? Icons.cloud_done_outlined
                        : Icons.cloud_off_outlined,
                  ),
                  const SizedBox(height: AppTheme.contentGap),
                  Text(
                    '${appStrings.t('wallet_health_version_prefix')}${health.version}',
                  ),
                  Text(
                    '${appStrings.t('wallet_health_transport_prefix')}${health.transport}',
                  ),
                  if (health.sdkRoot.isNotEmpty)
                    Text(
                      '${appStrings.t('wallet_health_root_prefix')}${health.sdkRoot}',
                    ),
                  if (health.errorMessage != null)
                    Text(
                      '${appStrings.t('wallet_health_error_prefix')}${health.errorMessage}',
                      style: const TextStyle(color: AppTheme.errorColor),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: AppTheme.sectionGap),
          XonovoSectionHeader(
            title: appStrings.t('wallet_section_account'),
            subtitle: _accountProfile == null
                ? appStrings.t('wallet_msg_hint_import_or_create_account')
                : appStrings.t('wallet_msg_account_signer_match'),
          ),
          const SizedBox(height: AppTheme.sectionGap),
          _sectionCard(
            context,
            title: appStrings.t('wallet_section_account'),
            children: <Widget>[
              if (_accountProfile == null)
                XonovoStatusChip(
                  text: appStrings.t('wallet_status_not_imported'),
                  color: AppTheme.warningColor,
                  icon: Icons.account_circle_outlined,
                )
              else
                XonovoStatusChip(
                  text: appStrings.t('wallet_status_bound'),
                  color: AppTheme.successColor,
                  icon: Icons.verified_user_outlined,
                ),
              const SizedBox(height: AppTheme.contentGap),
              if (_accountProfile != null)
                Text(
                  '${appStrings.t('wallet_label_address')}${_accountProfile!.address}',
                )
              else
                Text(
                  appStrings.t('wallet_label_status') +
                      appStrings.t('wallet_status_not_imported'),
                ),
              if (_accountProfile != null)
                Text(
                  '${appStrings.t('wallet_label_source')}: ${_accountProfile!.source.label}',
                ),
              if (_accountProfile != null)
                Text(
                  '${appStrings.t('wallet_label_private_key_preview')}: ${_accountProfile!.privateKeyPreview}',
                ),
              if (_accountProfile != null)
                Text(
                  '${appStrings.t('wallet_label_signer_key_id')} ${AccountSignerBinding.buildSignerKeyId(_accountProfile!.address)}',
                ),
              if (_accountProfile != null)
                Text(
                  '${appStrings.t('account_signer_status_prefix')}$_accountBindingStatus',
                ),
              if (_accountProfile != null)
                Text(
                  '${appStrings.t('account_signer_current_key_id')}$_currentSignerKeyId',
                ),
              if (_accountProfile != null && _expectedSignerKeyId.isNotEmpty)
                Text(
                  '${appStrings.t('account_signer_expected_key_id')}$_expectedSignerKeyId',
                ),
              if (_accountProfile != null && _accountBindingHint.isNotEmpty)
                Text(appStrings.t('wallet_label_notice') + _accountBindingHint),
              const SizedBox(height: AppTheme.sectionGap),
              TextField(
                controller: _mnemonicController,
                minLines: 2,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: appStrings.t('hint_mnemonic'),
                ),
              ),
              const SizedBox(height: AppTheme.contentGap),
              TextField(
                controller: _privateKeyController,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: appStrings.t('hint_private_key'),
                ),
              ),
              const SizedBox(height: AppTheme.contentGap),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  FilledButton.icon(
                    onPressed: _accountBusy ? null : _createMnemonicAccount,
                    icon: const Icon(Icons.auto_awesome_outlined),
                    label: Text(appStrings.t('btn_generate_account')),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: _accountBusy ? null : _importMnemonicAccount,
                    icon: const Icon(Icons.playlist_add_check_circle_outlined),
                    label: Text(appStrings.t('btn_import_mnemonic')),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: _accountBusy ? null : _importPrivateKeyAccount,
                    icon: const Icon(Icons.vpn_key_outlined),
                    label: Text(appStrings.t('btn_import_private_key')),
                  ),
                  OutlinedButton.icon(
                    onPressed: _accountBusy ? null : _clearAccount,
                    icon: const Icon(Icons.delete_outline),
                    label: Text(appStrings.t('btn_clear_account')),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: _accountBusy ? null : _rebindFromAccountCard,
                    icon: const Icon(Icons.link_outlined),
                    label: Text(appStrings.t('btn_rebind_signer')),
                  ),
                ],
              ),
              const SizedBox(height: AppTheme.contentGap),
              Text(
                appStrings.t('text_orange_notice'),
                style: const TextStyle(color: AppTheme.warningColor),
              ),
            ],
          ),
          if (_shouldShowBindingReminder) ...<Widget>[
            const SizedBox(height: AppTheme.sectionGap),
            XonovoSectionCard(
              title: appStrings.t('account_signer_unbound_title'),
              leading: const Icon(
                Icons.warning_amber_rounded,
                color: AppTheme.warningColor,
              ),
              children: <Widget>[
                Text(appStrings.t('text_bind_prompt')),
                if (_accountBindingHint.isNotEmpty)
                  Text(appStrings.t('text_reason') + _accountBindingHint),
                const SizedBox(height: AppTheme.contentGap),
                FilledButton.tonalIcon(
                  onPressed: _accountBusy ? null : _rebindFromAccountCard,
                  icon: const Icon(Icons.link_outlined),
                  label: Text(appStrings.t('rebind_now')),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppTheme.sectionGap),
          _sectionCard(
            context,
            title: appStrings.t('wallet_section_asset_query'),
            children: <Widget>[
              Text(
                appStrings.tf('wallet_demo_asset_novo', <String, String>{
                  'value': '0.00',
                }),
              ),
              Text(
                appStrings.tf('wallet_demo_asset_usdt', <String, String>{
                  'value': '0.00',
                }),
              ),
              Text(
                appStrings.tf('wallet_demo_asset_eth_plugin', <String, String>{
                  'value': '0.00',
                }),
              ),
              const SizedBox(height: AppTheme.sectionGap),
              FilledButton.icon(
                onPressed: _queryPortfolio,
                icon: const Icon(Icons.account_tree_outlined),
                label: Text(appStrings.t('btn_query_portfolio')),
              ),
              const SizedBox(height: AppTheme.contentGap),
              FilledButton.tonalIcon(
                onPressed: _queryAssetBalance,
                icon: const Icon(Icons.query_stats_outlined),
                label: Text(appStrings.t('btn_query_asset_balance')),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.sectionGap),
          _sectionCard(
            context,
            title: appStrings.t('wallet_section_transfer'),
            children: <Widget>[
              Text(_signerStrategyDescription()),
              const SizedBox(height: AppTheme.contentGap),
              _inputField(
                label: appStrings.t('wallet_label_domain'),
                controller: _domainController,
              ),
              _inputField(
                label: appStrings.t('wallet_label_chain'),
                controller: _chainController,
              ),
              _inputField(
                label: appStrings.t('dapp_auth_request_standard_label'),
                controller: _standardController,
              ),
              _inputField(
                label: appStrings.t('wallet_label_asset'),
                controller: _assetController,
              ),
              _inputField(
                label: appStrings.t('wallet_label_from'),
                controller: _fromController,
              ),
              _inputField(
                label: appStrings.t('wallet_label_to'),
                controller: _toController,
              ),
              _inputField(
                label: appStrings.t('wallet_label_amount'),
                controller: _amountController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
              ),
              _inputField(
                label: appStrings.t('wallet_label_memo'),
                controller: _memoController,
              ),
              FilledButton.icon(
                onPressed: _isTransfering ? null : _runTransferFlow,
                icon: _isTransfering
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send_outlined),
                label: Text(
                  _isTransfering
                      ? appStrings.t('text_wallet_transfer_processing')
                      : appStrings.t('btn_execute_transfer'),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.sectionGap),
          FutureBuilder<List<String>>(
            future: _surfaceFuture,
            builder:
                (BuildContext context, AsyncSnapshot<List<String>> snapshot) {
                  final methods = snapshot.data ?? const <String>[];
                  return XonovoSectionCard(
                    title: appStrings.t('wallet_section_sdk_methods'),
                    children: methods.isEmpty
                        ? <Widget>[
                            const SizedBox(height: AppTheme.contentGap),
                            XonovoEmptyState(
                              text: appStrings.t('text_not_available'),
                              icon: Icons.hourglass_empty_outlined,
                            ),
                          ]
                        : <Widget>[
                            const SizedBox(height: AppTheme.contentGap),
                            for (final method in methods)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 3,
                                ),
                                child: Text('• $method'),
                              ),
                          ],
                  );
                },
          ),
          const SizedBox(height: AppTheme.sectionGap),
          _sectionCard(
            context,
            title: appStrings.t('wallet_section_results'),
            children: <Widget>[
              const Text('wallet_getPortfolio'),
              const SizedBox(height: AppTheme.contentGap),
              XonovoCodeBlock(
                content: _portfolioResult.isEmpty
                    ? appStrings.t('text_no_result')
                    : _portfolioResult,
              ),
              const SizedBox(height: AppTheme.sectionGap),
              const Text('wallet_getAssetBalance'),
              const SizedBox(height: AppTheme.contentGap),
              XonovoCodeBlock(
                content: _assetBalanceResult.isEmpty
                    ? appStrings.t('text_no_result')
                    : _assetBalanceResult,
              ),
              const SizedBox(height: AppTheme.sectionGap),
              const Text('walletTransferWithSigner result'),
              const SizedBox(height: AppTheme.contentGap),
              XonovoCodeBlock(
                content: _transferFlowResult.isEmpty
                    ? appStrings.t('text_not_executed')
                    : _transferFlowResult,
                maxLines: null,
              ),
            ],
          ),
          const SizedBox(height: AppTheme.sectionGap),
          OutlinedButton.icon(
            onPressed: () {
              setState(_reload);
            },
            icon: const Icon(Icons.refresh),
            label: Text(appStrings.t('btn_reload_sdk')),
          ),
        ],
      ),
    );
  }

  String _signerStrategyDescription() {
    final appStrings = AppStrings.of(context);
    switch (widget.signerStrategy) {
      case SignerStrategy.aoemOnly:
        return appStrings.t('wallet_section_strategy_aoem_only');
      case SignerStrategy.aoemFirst:
        return appStrings.t('wallet_section_strategy_aoem_first');
      case SignerStrategy.localOnly:
        return appStrings.t('wallet_section_strategy_local_only');
    }
  }

  bool get _shouldShowBindingReminder {
    return _accountProfile != null && !_isAccountBound;
  }

  void _validateTransferSignerConfig(AppStrings appStrings, String algorithm) {
    final normalized = algorithm.trim().toLowerCase();
    if (widget.signerStrategy == SignerStrategy.aoemOnly &&
        normalized != 'mldsa') {
      throw StateError(
        appStrings.tf(
          'wallet_error_aoem_only_algorithm_required',
          <String, String>{'algorithm': algorithm},
        ),
      );
    }
  }
}
