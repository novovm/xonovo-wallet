import 'dart:async';

import 'package:flutter/material.dart';
import 'package:novovm_wallet_sdk/novovm_wallet_sdk.dart';
import 'package:xonovo_wallet/features/dapp/data/in_memory_dapp_callback_bridge.dart';
import 'package:xonovo_wallet/features/dapp/data/in_memory_dapp_callback_connector.dart';
import 'package:xonovo_wallet/features/dapp/data/method_channel_dapp_callback_connector.dart';
import 'package:xonovo_wallet/features/dapp/domain/dapp_callback_connector.dart';
import 'package:xonovo_wallet/features/dapp/presentation/dapp_hub_page.dart';
import 'package:xonovo_wallet/features/settings/presentation/settings_page.dart';
import 'package:xonovo_wallet/core/theme/app_theme.dart';
import 'package:xonovo_wallet/core/i18n/app_localizations.dart';
import 'package:xonovo_wallet/core/ui/design_system.dart';

import '../../../core/security/account_signer_binding.dart';
import '../../../core/security/local_signer_vault.dart';
import '../../../core/security/local_wallet_account_vault.dart';
import '../../../core/security/signer_strategy.dart';
import 'wallet_dashboard_page.dart';

const String _defaultRpcEndpoint = String.fromEnvironment(
  'NOVOVM_RPC_ENDPOINT',
  defaultValue: '',
);
const String _defaultDappCallbackConnectorMode = String.fromEnvironment(
  'NOVOVM_DAPP_CALLBACK_CONNECTOR',
  defaultValue: 'memory',
);

class HomeShellPage extends StatefulWidget {
  const HomeShellPage({
    super.key,
    this.sdkOverride,
    required this.currentLocale,
    required this.onLocaleChanged,
  });

  final NovovmWalletSdk? sdkOverride;
  final Locale? currentLocale;
  final ValueChanged<Locale?> onLocaleChanged;

  @override
  State<HomeShellPage> createState() => _HomeShellPageState();
}

class _HomeShellPageState extends State<HomeShellPage> {
  final LocalSignerVault _signerVault = LocalSignerVault();
  final LocalWalletAccountVault _accountVault = LocalWalletAccountVault();
  final InMemoryDappCallbackBridge _dappCallbackBridge =
      InMemoryDappCallbackBridge();
  late final DappCallbackConnector _dappCallbackConnector;
  late final bool _autoDispatchCallbackOutbox;
  late NovovmWalletSdk _sdk;
  String _rpcEndpoint = _defaultRpcEndpoint;
  SignerStrategy _signerStrategy = SignerStrategy.aoemFirst;
  int _currentIndex = 0;
  bool _hasAccount = false;
  bool _isAccountSignerBound = true;
  bool _bindingBusy = false;
  String _bindingHintText = '';
  String _bindingStatusText = 'text_detecting';
  String _currentSignerKeyId = LocalSignerVault.defaultKeyId;
  String _expectedSignerKeyId = '';
  int _securityCheckVersion = 0;

  @override
  void initState() {
    super.initState();
    _autoDispatchCallbackOutbox = _isNativeCallbackConnectorMode();
    _dappCallbackConnector = _buildDappCallbackConnector();
    _sdk = _buildSdk();
    _loadSignerStrategy();
    unawaited(_refreshGlobalBindingState());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_bindingStatusText == 'text_detecting') {
      _bindingStatusText = AppStrings.of(context).t('text_detecting');
    }
  }

  @override
  void didUpdateWidget(covariant HomeShellPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentLocale != widget.currentLocale) {
      unawaited(_refreshGlobalBindingState());
    }
  }

  @override
  void dispose() {
    _dappCallbackBridge.dispose();
    super.dispose();
  }

  NovovmWalletSdk _buildSdk() {
    if (widget.sdkOverride != null) {
      return widget.sdkOverride!;
    }
    final endpoint = _rpcEndpoint.trim();
    return PlatformNovovmWalletSdk(
      endpoint: endpoint.isEmpty ? null : endpoint,
    );
  }

  DappCallbackConnector _buildDappCallbackConnector() {
    if (_isNativeCallbackConnectorMode()) {
      return MethodChannelDappCallbackConnector(
        channelName: 'method_channel_connector',
      );
    }
    return InMemoryDappCallbackConnector(channelName: 'home_debug_connector');
  }

  bool _isNativeCallbackConnectorMode() {
    final mode = _defaultDappCallbackConnectorMode.trim().toLowerCase();
    return mode == 'method_channel' || mode == 'native';
  }

  void _updateRpcEndpoint(String value) {
    setState(() {
      _rpcEndpoint = value.trim();
      _sdk = _buildSdk();
    });
  }

  Future<void> _loadSignerStrategy() async {
    final strategy = await _signerVault.readSignerStrategy();
    if (!mounted) {
      return;
    }
    setState(() {
      _signerStrategy = strategy;
    });
  }

  Future<void> _updateSignerStrategy(SignerStrategy strategy) async {
    await _signerVault.writeSignerStrategy(strategy);
    if (!mounted) {
      return;
    }
    setState(() {
      _signerStrategy = strategy;
    });
  }

  void _onSecurityStateChanged() {
    unawaited(_refreshGlobalBindingState());
  }

  Future<void> _refreshGlobalBindingState() async {
    final int checkVersion = ++_securityCheckVersion;
    final state = await _readGlobalBindingState();
    if (!mounted || checkVersion != _securityCheckVersion) {
      return;
    }
    final appStrings = AppStrings.of(context);
    setState(() {
      _hasAccount = state.hasAccount;
      _isAccountSignerBound = state.isBound;
      _bindingStatusText = appStrings.t(state.statusTextKey);
      _bindingHintText = state.hintTextKeys
          .map((String key) => appStrings.t(key))
          .join('，');
      _currentSignerKeyId = state.currentSignerKeyId;
      _expectedSignerKeyId = state.expectedSignerKeyId;
    });
  }

  Future<
    ({
      bool hasAccount,
      bool isBound,
      String statusTextKey,
      List<String> hintTextKeys,
      String currentSignerKeyId,
      String expectedSignerKeyId,
    })
  >
  _readGlobalBindingState() async {
    final account = await _accountVault.readAccount();
    final signerKeyId = await _signerVault.readKeyId();
    final signerSecret = await _signerVault.readSecretBase64();
    if (account == null) {
      return (
        hasAccount: false,
        isBound: true,
        statusTextKey: 'wallet_status_not_imported',
        hintTextKeys: <String>['wallet_hint_import_or_create_account'],
        currentSignerKeyId: signerKeyId,
        expectedSignerKeyId: '',
      );
    }
    final expectedSignerKeyId = AccountSignerBinding.buildSignerKeyId(
      account.address,
    );
    final expectedSecret = AccountSignerBinding.privateKeyHexToBase64(
      account.privateKeyHex,
    );
    if (signerSecret == null || signerSecret.isEmpty) {
      return (
        hasAccount: true,
        isBound: false,
        statusTextKey: 'wallet_status_unbound',
        hintTextKeys: <String>['wallet_hint_signer_secret_missing'],
        currentSignerKeyId: signerKeyId,
        expectedSignerKeyId: expectedSignerKeyId,
      );
    }
    final mismatchReasonKeys = <String>[];
    if (signerKeyId != expectedSignerKeyId) {
      mismatchReasonKeys.add('wallet_mismatch_key_id');
    }
    if (signerSecret != expectedSecret) {
      mismatchReasonKeys.add('wallet_mismatch_secret');
    }
    if (mismatchReasonKeys.isNotEmpty) {
      return (
        hasAccount: true,
        isBound: false,
        statusTextKey: 'wallet_status_unbound',
        hintTextKeys: mismatchReasonKeys,
        currentSignerKeyId: signerKeyId,
        expectedSignerKeyId: expectedSignerKeyId,
      );
    }
    return (
      hasAccount: true,
      isBound: true,
      statusTextKey: 'wallet_status_bound',
      hintTextKeys: <String>['wallet_msg_account_signer_match'],
      currentSignerKeyId: signerKeyId,
      expectedSignerKeyId: expectedSignerKeyId,
    );
  }

  Future<void> _rebindAccountSigner() async {
    if (_bindingBusy) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final appStrings = AppStrings.of(context);
    setState(() {
      _bindingBusy = true;
    });
    try {
      final account = await _accountVault.readAccount();
      if (account == null) {
        if (!mounted) {
          return;
        }
        messenger.showSnackBar(
          SnackBar(
            content: Text(appStrings.t('wallet_no_account')),
          ),
        );
        return;
      }
      final currentAlgorithm = await _signerVault.readAlgorithm();
      final bindAlgorithm = _signerStrategy == SignerStrategy.aoemOnly
          ? 'mldsa'
          : currentAlgorithm;
      await AccountSignerBinding.bindAccountToSigner(
        signerVault: _signerVault,
        account: account,
        algorithm: bindAlgorithm,
      );
      if (_signerStrategy == SignerStrategy.aoemOnly) {
        await _signerVault.writeAlgorithm('mldsa');
      }
      await _refreshGlobalBindingState();
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(appStrings.t('wallet_msg_rebind_done')),
        ),
      );
    } catch (e) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${appStrings.t('wallet_msg_rebind_failed')}: $e',
          ),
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

  Widget _buildGlobalBindingBanner(AppStrings appStrings) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: XonovoSectionCard(
        title: appStrings.t('card_binding_reminder_title'),
        leading: Icon(
          Icons.warning_amber_rounded,
          color: Colors.orange.shade900,
        ),
        padding: const EdgeInsets.all(14),
        children: <Widget>[
          Text(
            '${appStrings.t('account_signer_status_prefix')}$_bindingStatusText',
            style: const TextStyle(fontSize: 13),
          ),
          Text(
            '${appStrings.t('account_signer_current_key_id')}$_currentSignerKeyId',
            style: const TextStyle(fontSize: 13),
          ),
          if (_expectedSignerKeyId.isNotEmpty)
            Text(
              '${appStrings.t('account_signer_expected_key_id')}$_expectedSignerKeyId',
              style: const TextStyle(fontSize: 13),
            ),
          if (_bindingHintText.isNotEmpty)
            Text(
              '${appStrings.t('account_signer_reason_prefix')}$_bindingHintText',
              style: const TextStyle(fontSize: 13),
            ),
          const SizedBox(height: 8),
          FilledButton.tonalIcon(
            key: const Key('homeShellRebindButton'),
            onPressed: _bindingBusy ? null : _rebindAccountSigner,
            icon: const Icon(Icons.link_outlined),
            label: Text(appStrings.t('rebind_now')),
          ),
        ],
      ),
    );
  }

  bool get _shouldShowGlobalBindingBanner =>
      _hasAccount && !_isAccountSignerBound;

  @override
  Widget build(BuildContext context) {
    final appStrings = AppStrings.of(context);
    final pages = <Widget>[
      WalletDashboardPage(
        sdk: _sdk,
        signerStrategy: _signerStrategy,
        onSecurityStateChanged: _onSecurityStateChanged,
      ),
      DappHubPage(
        sdk: _sdk,
        signerStrategy: _signerStrategy,
        callbackBridge: _dappCallbackBridge,
        callbackConnector: _dappCallbackConnector,
        autoDispatchCallbackOutbox: _autoDispatchCallbackOutbox,
      ),
      SettingsPage(
        sdk: _sdk,
        rpcEndpoint: _rpcEndpoint,
        onApplyEndpoint: _updateRpcEndpoint,
        signerStrategy: _signerStrategy,
        onApplySignerStrategy: _updateSignerStrategy,
        currentLocale: widget.currentLocale,
        onLocaleChanged: widget.onLocaleChanged,
        onSecurityStateChanged: _onSecurityStateChanged,
      ),
    ];

    final titles = <String>[
      appStrings.t('tab_wallet'),
      appStrings.t('tab_dapp'),
      appStrings.t('tab_settings'),
    ];

    return Scaffold(
      appBar: AppBar(
        title: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          transitionBuilder: (
            Widget child,
            Animation<double> animation,
          ) {
            final inAnimation = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
            );
            return FadeTransition(
              opacity: inAnimation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.08),
                  end: Offset.zero,
                ).animate(inAnimation),
                child: child,
              ),
            );
          },
          child: Text(
            titles[_currentIndex],
            key: ValueKey<String>(titles[_currentIndex]),
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      ),
      body: SafeArea(
        child: Container(
          decoration: AppTheme.scaffoldBackground(context),
          child: Column(
            children: <Widget>[
              if (_shouldShowGlobalBindingBanner)
                _buildGlobalBindingBanner(appStrings),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 360),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (
                    Widget child,
                    Animation<double> animation,
                  ) {
                    final inAnimation = CurvedAnimation(
                      parent: animation,
                      curve: Curves.easeOutCubic,
                    );
                    return FadeTransition(
                      opacity: inAnimation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.02),
                          end: Offset.zero,
                        ).animate(inAnimation),
                        child: child,
                      ),
                    );
                  },
                  child: KeyedSubtree(
                    key: ValueKey<int>(_currentIndex),
                    child: pages[_currentIndex],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (int index) {
          setState(() {
            _currentIndex = index;
          });
          _onSecurityStateChanged();
        },
        destinations: <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet),
            label: appStrings.t('tab_wallet'),
          ),
          NavigationDestination(
            icon: Icon(Icons.language_outlined),
            selectedIcon: Icon(Icons.language),
            label: appStrings.t('tab_dapp'),
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: appStrings.t('tab_settings'),
          ),
        ],
      ),
    );
  }
}
