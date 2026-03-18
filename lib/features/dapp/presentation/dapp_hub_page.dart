import 'dart:async';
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

import '../data/dapp_callback_outbox_dispatcher.dart';
import '../data/in_memory_dapp_callback_bridge.dart';
import '../data/local_dapp_callback_outbox_vault.dart';
import '../data/local_dapp_navigation_policy_vault.dart';
import '../data/local_dapp_authorization_policy_vault.dart';
import '../data/local_dapp_session_vault.dart';
import '../domain/dapp_authorization.dart';
import '../domain/dapp_authorization_outcome.dart';
import '../domain/dapp_authorization_policy.dart';
import '../domain/dapp_bridge_capabilities.dart';
import '../domain/dapp_bridge_error.dart';
import '../domain/dapp_callback_bridge.dart';
import '../domain/dapp_callback_connector.dart';
import '../domain/dapp_callback_event.dart';
import '../domain/dapp_session.dart';
import 'dapp_bridge_demo_html.dart';
import 'dapp_webview_page.dart';

class DappHubPage extends StatefulWidget {
  const DappHubPage({
    super.key,
    NovovmWalletSdk? sdk,
    SignerStrategy? signerStrategy,
    LocalDappSessionVault? vault,
    LocalDappAuthorizationPolicyVault? policyVault,
    LocalDappCallbackOutboxVault? outboxVault,
    LocalDappNavigationPolicyVault? navigationPolicyVault,
    DappCallbackBridge? callbackBridge,
    DappCallbackConnector? callbackConnector,
    bool autoDispatchCallbackOutbox = false,
    ValueChanged<DappAuthorizationOutcome>? onAuthorizationResolved,
  }) : _sdk = sdk,
       _signerStrategy = signerStrategy,
       _vault = vault,
       _policyVault = policyVault,
       _outboxVault = outboxVault,
       _navigationPolicyVault = navigationPolicyVault,
       _callbackBridge = callbackBridge,
       _callbackConnector = callbackConnector,
       _autoDispatchCallbackOutbox = autoDispatchCallbackOutbox,
       _onAuthorizationResolved = onAuthorizationResolved;

  final NovovmWalletSdk? _sdk;
  final SignerStrategy? _signerStrategy;
  final LocalDappSessionVault? _vault;
  final LocalDappAuthorizationPolicyVault? _policyVault;
  final LocalDappCallbackOutboxVault? _outboxVault;
  final LocalDappNavigationPolicyVault? _navigationPolicyVault;
  final DappCallbackBridge? _callbackBridge;
  final DappCallbackConnector? _callbackConnector;
  final bool _autoDispatchCallbackOutbox;
  final ValueChanged<DappAuthorizationOutcome>? _onAuthorizationResolved;

  @override
  State<DappHubPage> createState() => _DappHubPageState();
}

class _DappHubPageState extends State<DappHubPage> with WidgetsBindingObserver {
  final LocalSignerVault _signerVault = LocalSignerVault();
  final LocalWalletAccountVault _accountVault = LocalWalletAccountVault();
  final LocalSecurityUnlockVault _unlockVault = LocalSecurityUnlockVault();

  late NovovmWalletSdk _sdk;
  late SignerStrategy _signerStrategy;
  late final LocalDappSessionVault _vault;
  late final LocalDappAuthorizationPolicyVault _policyVault;
  late LocalDappCallbackOutboxVault _outboxVault;
  late LocalDappNavigationPolicyVault _navigationPolicyVault;
  late DappCallbackBridge _callbackBridge;
  DappCallbackConnector? _callbackConnector;
  StreamSubscription<DappCallbackEvent>? _callbackSubscription;
  Timer? _rememberedApprovalTicker;
  bool _ownsCallbackBridge = false;
  bool _isAppInForeground = true;
  late final TextEditingController _nameController;
  late final TextEditingController _urlController;
  late final TextEditingController _authOriginController;
  late final TextEditingController _authMessageController;
  late final TextEditingController _authDomainController;
  late final TextEditingController _authChainController;
  late final TextEditingController _authStandardController;
  late final TextEditingController _authAssetController;
  late final TextEditingController _authToController;
  late final TextEditingController _authAmountController;
  late final TextEditingController _authMemoController;
  late final TextEditingController _crossOriginHostsController;

  bool _busy = false;
  List<DappSession> _sessions = const <DappSession>[];
  DappAuthorizationType _authType = DappAuthorizationType.signMessage;
  String _authorizationResult = '';
  final List<String> _authorizationResultHistory = <String>[];
  String _dispatchResult = '';
  List<DappCallbackEvent> _callbackEvents = const <DappCallbackEvent>[];
  int _pendingCallbackCount = 0;
  int _deadLetterCallbackCount = 0;
  bool _dispatchBusy = false;
  bool _navigationPolicyBusy = false;
  Set<String> _allowedCrossOriginHosts = const <String>{};
  List<DappRememberedCrossOriginApproval> _rememberedCrossOriginApprovals =
      const <DappRememberedCrossOriginApproval>[];
  static const String _zeroAddress =
      '0x0000000000000000000000000000000000000000';
  static const Duration _rememberPolicyTtl = Duration(minutes: 10);
  static const Duration _crossOriginRememberTtl = Duration(minutes: 10);
  static const Duration _rememberedApprovalRefreshInterval = Duration(
    seconds: 5,
  );
  static const double _sendTxAutoApproveMaxAmount = 1.0;
  static const int _callbackHistoryLimit = 8;
  static const int _authorizationResultHistoryLimit = 5;

  static const List<(String, String)> _recommendedDapps = <(String, String)>[
    ('NOVO Swap', 'https://swap.novovm.org'),
    ('NOVO Governance', 'https://dao.novovm.org'),
    ('NOVO NFT', 'https://nft.novovm.org'),
    ('NOVO Bridge', 'https://bridge.novovm.org'),
  ];
  static const String _bridgeDemoOrigin = 'https://demo.xonovo.wallet';
  static const String _bridgeDemoName = 'XONOVO Bridge Demo';
  static const Set<String> _trustedCrossOriginNavigationHosts = <String>{
    'novovm.org',
    'swap.novovm.org',
    'dao.novovm.org',
    'nft.novovm.org',
    'bridge.novovm.org',
    'explorer.novovm.org',
    'docs.novovm.org',
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sdk = widget._sdk ?? PlatformNovovmWalletSdk();
    _signerStrategy = widget._signerStrategy ?? SignerStrategy.aoemFirst;
    _vault = widget._vault ?? LocalDappSessionVault();
    _policyVault = widget._policyVault ?? LocalDappAuthorizationPolicyVault();
    _outboxVault = widget._outboxVault ?? LocalDappCallbackOutboxVault();
    _navigationPolicyVault =
        widget._navigationPolicyVault ?? LocalDappNavigationPolicyVault();
    _callbackConnector = widget._callbackConnector;
    _configureCallbackBridge(widget._callbackBridge);
    _nameController = TextEditingController();
    _urlController = TextEditingController();
    _authOriginController = TextEditingController();
    _authMessageController = TextEditingController();
    _authDomainController = TextEditingController(text: 'evm_plugin');
    _authChainController = TextEditingController(text: '1');
    _authStandardController = TextEditingController(text: 'native');
    _authAssetController = TextEditingController(text: 'NOVO');
    _authToController = TextEditingController(
      text: '0x1111111111111111111111111111111111111111',
    );
    _authAmountController = TextEditingController(text: '0.01');
    _authMemoController = TextEditingController();
    _allowedCrossOriginHosts = _trustedCrossOriginNavigationHosts;
    _crossOriginHostsController = TextEditingController(
      text: _formatCrossOriginHosts(_allowedCrossOriginHosts),
    );
    _loadSessions();
    unawaited(_refreshOutboxCounters());
    unawaited(_loadNavigationPolicy());
    _startRememberedApprovalTicker();
    if (widget._autoDispatchCallbackOutbox) {
      unawaited(
        _dispatchPendingCallbacks(
          silent: true,
          trigger: 'startup_auto_dispatch',
        ),
      );
    }
  }

  @override
  void didUpdateWidget(covariant DappHubPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget._sdk != widget._sdk && widget._sdk != null) {
      _sdk = widget._sdk!;
    }
    if (oldWidget._signerStrategy != widget._signerStrategy &&
        widget._signerStrategy != null) {
      _signerStrategy = widget._signerStrategy!;
    }
    if (oldWidget._outboxVault != widget._outboxVault &&
        widget._outboxVault != null) {
      _outboxVault = widget._outboxVault!;
      unawaited(_refreshOutboxCounters());
    }
    if (oldWidget._navigationPolicyVault != widget._navigationPolicyVault &&
        widget._navigationPolicyVault != null) {
      _navigationPolicyVault = widget._navigationPolicyVault!;
      unawaited(_loadNavigationPolicy());
    }
    if (oldWidget._callbackBridge != widget._callbackBridge) {
      _configureCallbackBridge(widget._callbackBridge);
    }
    if (oldWidget._callbackConnector != widget._callbackConnector) {
      _callbackConnector = widget._callbackConnector;
      if (widget._autoDispatchCallbackOutbox) {
        unawaited(
          _dispatchPendingCallbacks(
            silent: true,
            trigger: 'connector_updated_auto_dispatch',
          ),
        );
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final appStrings = AppStrings.of(context);
    _authorizationResult = appStrings.t('dapp_authorization_not_initiated');
    _dispatchResult = appStrings.t('text_not_executed');
  }

  String _t(String key, [Map<String, String> args = const <String, String>{}]) {
    return AppStrings.of(context).tf(key, args);
  }

  @override
  void dispose() {
    unawaited(_callbackSubscription?.cancel() ?? Future<void>.value());
    WidgetsBinding.instance.removeObserver(this);
    _rememberedApprovalTicker?.cancel();
    if (_ownsCallbackBridge && _callbackBridge is InMemoryDappCallbackBridge) {
      (_callbackBridge as InMemoryDappCallbackBridge).dispose();
    }
    _nameController.dispose();
    _urlController.dispose();
    _authOriginController.dispose();
    _authMessageController.dispose();
    _authDomainController.dispose();
    _authChainController.dispose();
    _authStandardController.dispose();
    _authAssetController.dispose();
    _authToController.dispose();
    _authAmountController.dispose();
    _authMemoController.dispose();
    _crossOriginHostsController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final isForeground = state == AppLifecycleState.resumed;
    if (isForeground == _isAppInForeground) {
      return;
    }
    _isAppInForeground = isForeground;
    _syncRememberedApprovalTicker();
    if (isForeground) {
      unawaited(_refreshRememberedCrossOriginApprovals());
    }
  }

  void _startRememberedApprovalTicker() {
    _syncRememberedApprovalTicker();
  }

  void _syncRememberedApprovalTicker() {
    final shouldRun =
        mounted &&
        _isAppInForeground &&
        _rememberedCrossOriginApprovals.isNotEmpty;
    if (!shouldRun) {
      _rememberedApprovalTicker?.cancel();
      _rememberedApprovalTicker = null;
      return;
    }
    if (_rememberedApprovalTicker != null) {
      return;
    }
    _rememberedApprovalTicker = Timer.periodic(
      _rememberedApprovalRefreshInterval,
      (_) {
        if (!mounted || !_isAppInForeground) {
          return;
        }
        unawaited(_refreshRememberedCrossOriginApprovals());
      },
    );
  }

  void _configureCallbackBridge(DappCallbackBridge? providedBridge) {
    unawaited(_callbackSubscription?.cancel() ?? Future<void>.value());
    if (_ownsCallbackBridge && _callbackBridge is InMemoryDappCallbackBridge) {
      (_callbackBridge as InMemoryDappCallbackBridge).dispose();
    }
    if (providedBridge == null) {
      _callbackBridge = InMemoryDappCallbackBridge();
      _ownsCallbackBridge = true;
    } else {
      _callbackBridge = providedBridge;
      _ownsCallbackBridge = false;
    }
    _callbackEvents = _callbackBridge.readRecent(limit: _callbackHistoryLimit);
    _callbackSubscription = _callbackBridge.watch().listen((_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _callbackEvents = _callbackBridge.readRecent(
          limit: _callbackHistoryLimit,
        );
      });
    });
  }

  Future<void> _refreshOutboxCounters() async {
    final pending = await _outboxVault.readPending(limit: 1000);
    final deadLetters = await _outboxVault.readDeadLetters(limit: 1000);
    if (!mounted) {
      return;
    }
    setState(() {
      _pendingCallbackCount = pending.length;
      _deadLetterCallbackCount = deadLetters.length;
    });
  }

  Future<void> _loadSessions() async {
    final sessions = await _vault.readSessions();
    if (!mounted) {
      return;
    }
    setState(() {
      _sessions = sessions;
      if (_authOriginController.text.trim().isEmpty && sessions.isNotEmpty) {
        _authOriginController.text = sessions.first.origin;
      }
    });
  }

  Future<void> _loadNavigationPolicy() async {
    final hosts = await _navigationPolicyVault.readAllowedCrossOriginHosts(
      fallbackHosts: _trustedCrossOriginNavigationHosts,
    );
    final rememberedApprovals = await _navigationPolicyVault
        .readRememberedCrossOriginApprovals();
    if (!mounted) {
      return;
    }
    setState(() {
      _allowedCrossOriginHosts = hosts;
      _rememberedCrossOriginApprovals = rememberedApprovals;
      _crossOriginHostsController.text = _formatCrossOriginHosts(hosts);
    });
    _syncRememberedApprovalTicker();
  }

  Future<void> _refreshRememberedCrossOriginApprovals() async {
    final rememberedApprovals = await _navigationPolicyVault
        .readRememberedCrossOriginApprovals();
    if (!mounted) {
      return;
    }
    setState(() {
      _rememberedCrossOriginApprovals = rememberedApprovals;
    });
    _syncRememberedApprovalTicker();
  }

  Future<void> _saveNavigationPolicy() async {
    if (_navigationPolicyBusy) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final hosts = parseNavigationHostAllowListInput(
      _crossOriginHostsController.text,
    );
    setState(() {
      _navigationPolicyBusy = true;
    });
    try {
      await _navigationPolicyVault.writeAllowedCrossOriginHosts(hosts);
      if (!mounted) {
        return;
      }
      await _loadNavigationPolicy();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _t('dapp_toast_nav_whitelist_saved', {
              'count': hosts.length.toString(),
            }),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _t('dapp_toast_nav_whitelist_save_failed', {'error': e.toString()}),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _navigationPolicyBusy = false;
        });
      }
    }
  }

  Future<void> _restoreDefaultNavigationPolicy() async {
    if (_navigationPolicyBusy) {
      return;
    }
    setState(() {
      _navigationPolicyBusy = true;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _navigationPolicyVault.writeAllowedCrossOriginHosts(
        _trustedCrossOriginNavigationHosts,
      );
      if (!mounted) {
        return;
      }
      await _loadNavigationPolicy();
      messenger.showSnackBar(
        SnackBar(
          content: Text(_t('dapp_toast_nav_whitelist_restored_default')),
        ),
      );
    } catch (e) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _t('dapp_toast_nav_whitelist_restore_failed', {
              'error': e.toString(),
            }),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _navigationPolicyBusy = false;
        });
      }
    }
  }

  Future<void> _clearRememberedCrossOriginApprovals() async {
    if (_navigationPolicyBusy) {
      return;
    }
    setState(() {
      _navigationPolicyBusy = true;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _navigationPolicyVault.clearRememberedCrossOriginApprovals();
      if (!mounted) {
        return;
      }
      await _loadNavigationPolicy();
      messenger.showSnackBar(
        SnackBar(content: Text(_t('dapp_toast_remember_memory_cleared'))),
      );
    } catch (e) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _t('dapp_toast_remember_memory_clear_failed', {
              'error': e.toString(),
            }),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _navigationPolicyBusy = false;
        });
      }
    }
  }

  Future<void> _clearRememberedCrossOriginApprovalsForOrigin(
    String sessionOrigin,
  ) async {
    if (_navigationPolicyBusy) {
      return;
    }
    setState(() {
      _navigationPolicyBusy = true;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _navigationPolicyVault
          .clearRememberedCrossOriginApprovalsForSessionOrigin(
            sessionOrigin: sessionOrigin,
          );
      if (!mounted) {
        return;
      }
      await _loadNavigationPolicy();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _t('dapp_toast_remember_origin_cleared', {'origin': sessionOrigin}),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _t('dapp_toast_remember_origin_clear_failed', {
              'error': e.toString(),
            }),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _navigationPolicyBusy = false;
        });
      }
    }
  }

  Future<bool> _isRememberedCrossOriginApproval(
    String sessionOrigin,
    String targetHost,
  ) {
    return _navigationPolicyVault.hasRememberedCrossOriginApproval(
      sessionOrigin: sessionOrigin,
      targetHost: targetHost,
    );
  }

  Future<void> _rememberCrossOriginApproval(
    String sessionOrigin,
    String targetHost,
    Duration ttl,
  ) {
    return _navigationPolicyVault.rememberCrossOriginApproval(
      sessionOrigin: sessionOrigin,
      targetHost: targetHost,
      ttl: ttl,
    );
  }

  Future<void> _removeRememberedCrossOriginApproval(
    DappRememberedCrossOriginApproval approval,
  ) async {
    if (_navigationPolicyBusy) {
      return;
    }
    setState(() {
      _navigationPolicyBusy = true;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _navigationPolicyVault.clearRememberedCrossOriginApproval(
        sessionOrigin: approval.sessionOrigin,
        targetHost: approval.targetHost,
      );
      if (!mounted) {
        return;
      }
      await _loadNavigationPolicy();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _t('dapp_toast_approval_deleted', {'target': approval.targetHost}),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _t('dapp_toast_approval_delete_failed', {'error': e.toString()}),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _navigationPolicyBusy = false;
        });
      }
    }
  }

  String _formatCrossOriginHosts(Set<String> hosts) {
    final list = hosts.toList()..sort();
    return list.join('\n');
  }

  List<({String origin, List<DappRememberedCrossOriginApproval> approvals})>
  _buildRememberedApprovalGroups() {
    if (_rememberedCrossOriginApprovals.isEmpty) {
      return const <
        ({String origin, List<DappRememberedCrossOriginApproval> approvals})
      >[];
    }
    final grouped = <String, List<DappRememberedCrossOriginApproval>>{};
    for (final approval in _rememberedCrossOriginApprovals) {
      grouped.putIfAbsent(
        approval.sessionOrigin,
        () => <DappRememberedCrossOriginApproval>[],
      );
      grouped[approval.sessionOrigin]!.add(approval);
    }
    final origins = grouped.keys.toList()..sort();
    return origins
        .map(
          (origin) => (
            origin: origin,
            approvals: grouped[origin] ?? <DappRememberedCrossOriginApproval>[],
          ),
        )
        .toList();
  }

  String _formatRememberedApprovalRemain(DateTime expiresAtUtc) {
    final now = DateTime.now().toUtc();
    final remain = expiresAtUtc.difference(now);
    if (remain <= Duration.zero) {
      return _t('dapp_remember_expired');
    }
    final minutes = remain.inMinutes;
    if (minutes >= 1) {
      return _t('dapp_remember_status_remaining_minutes', {
        'minutes': (minutes + 1).toString(),
      });
    }
    final seconds = remain.inSeconds;
    if (seconds >= 1) {
      return _t('dapp_remember_status_remaining_seconds', {
        'seconds': seconds.toString(),
      });
    }
    return _t('dapp_remember_status_soon');
  }

  Future<void> _connectDapp() async {
    if (_busy) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final name = _nameController.text.trim();
    final rawUrl = _urlController.text.trim();
    if (rawUrl.isEmpty) {
      messenger.showSnackBar(
        SnackBar(content: Text(_t('dapp_toast_input_dapp_url'))),
      );
      return;
    }

    setState(() {
      _busy = true;
    });
    try {
      final normalizedOrigin = _vault.normalizeOrigin(rawUrl);
      final now = DateTime.now().toUtc().toIso8601String();
      final displayName = name.isEmpty ? normalizedOrigin : name;
      await _vault.upsertSession(
        DappSession(
          origin: normalizedOrigin,
          displayName: displayName,
          allowSignMessage: true,
          allowSendTransaction: true,
          connectedAtIso8601: now,
        ),
      );
      _urlController.clear();
      _nameController.clear();
      await _loadSessions();
      messenger.showSnackBar(
        SnackBar(
          content: Text(_t('dapp_toast_connected', {'name': displayName})),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _t('dapp_toast_connect_failed', {'error': e.toString()}),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Future<void> _disconnectDapp(DappSession session) async {
    if (_busy) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
    });
    try {
      await _vault.removeSessionByOrigin(session.origin);
      await _policyVault.clearPoliciesForOrigin(session.origin);
      await _loadSessions();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _t('dapp_toast_disconnected', {'name': session.displayName}),
          ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _t('dapp_toast_disconnect_failed', {'error': e.toString()}),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Future<void> _clearAuthorizationPolicies(DappSession session) async {
    if (_busy) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
    });
    try {
      await _policyVault.clearPoliciesForOrigin(session.origin);
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _t('dapp_toast_policy_cleared', {'name': session.displayName}),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _t('dapp_toast_policy_clear_failed', {'error': e.toString()}),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Future<void> _updateSessionPermissions(
    DappSession session, {
    bool? allowSignMessage,
    bool? allowSendTransaction,
  }) async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
    });
    try {
      await _vault.upsertSession(
        session.copyWith(
          allowSignMessage: allowSignMessage,
          allowSendTransaction: allowSendTransaction,
        ),
      );
      await _loadSessions();
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  DappSession? _findSessionByOrigin(String origin) {
    for (final session in _sessions) {
      if (session.origin == origin) {
        return session;
      }
    }
    return null;
  }

  Future<void> _openDappWebview(DappSession session) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) {
          return DappWebviewPage(
            dappName: session.displayName,
            initialUrl: session.origin,
            onWalletRequest: _handleWebviewWalletRequest,
            onBridgeStateRequested: _buildWebviewBridgeStateSnapshot,
            allowedCrossOriginHosts: _allowedCrossOriginHosts,
            rememberWhitelistedCrossOriginTtl: _crossOriginRememberTtl,
            isWhitelistedCrossOriginRemembered:
                _isRememberedCrossOriginApproval,
            onRememberWhitelistedCrossOrigin: _rememberCrossOriginApproval,
          );
        },
      ),
    );
    if (!mounted) {
      return;
    }
    await _loadNavigationPolicy();
  }

  Future<void> _openBuiltInBridgeDemo() async {
    await _openBuiltInBridgeDemoPage(autoRunSmoke: false);
  }

  Future<void> _openBuiltInBridgeDemoWithSmoke() async {
    await _openBuiltInBridgeDemoPage(autoRunSmoke: true);
  }

  Future<void> _openBuiltInBridgeDemoPage({required bool autoRunSmoke}) async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
    });
    try {
      final now = DateTime.now().toUtc().toIso8601String();
      var session = _findSessionByOrigin(_bridgeDemoOrigin);
      if (session == null) {
        session = DappSession(
          origin: _bridgeDemoOrigin,
          displayName: _bridgeDemoName,
          allowSignMessage: true,
          allowSendTransaction: true,
          connectedAtIso8601: now,
        );
        await _vault.upsertSession(session);
        await _loadSessions();
      }
      final demoSession = session;
      if (!mounted) {
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (BuildContext context) {
            return DappWebviewPage(
              dappName: demoSession.displayName,
              initialUrl: demoSession.origin,
              initialHtml: buildDappBridgeDemoHtml(autoRunSmoke: autoRunSmoke),
              bridgeContextUrl: demoSession.origin,
              onWalletRequest: _handleWebviewWalletRequest,
              onBridgeStateRequested: _buildWebviewBridgeStateSnapshot,
              allowedCrossOriginHosts: _allowedCrossOriginHosts,
              rememberWhitelistedCrossOriginTtl: _crossOriginRememberTtl,
              isWhitelistedCrossOriginRemembered:
                  _isRememberedCrossOriginApproval,
              onRememberWhitelistedCrossOrigin: _rememberCrossOriginApproval,
            );
          },
        ),
      );
      if (mounted) {
        await _loadNavigationPolicy();
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      } else {
        _busy = false;
      }
    }
  }

  Future<void> _simulateAuthorizationRequest() async {
    if (_busy) {
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final rawOrigin = _authOriginController.text.trim();
    if (rawOrigin.isEmpty) {
      messenger.showSnackBar(
        SnackBar(content: Text(_t('dapp_toast_input_request_origin'))),
      );
      return;
    }

    late final String normalizedOrigin;
    try {
      normalizedOrigin = _vault.normalizeOrigin(rawOrigin);
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _t('dapp_toast_origin_validation_failed', {'error': e.toString()}),
          ),
        ),
      );
      return;
    }

    final session = _findSessionByOrigin(normalizedOrigin);
    if (session == null) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _t('dapp_toast_no_connected_session', <String, String>{
              'origin': rawOrigin,
            }),
          ),
        ),
      );
      return;
    }

    final message = _authMessageController.text.trim();
    final domain = _authDomainController.text.trim();
    final chain = _authChainController.text.trim();
    final standard = _authStandardController.text.trim();
    final assetId = _authAssetController.text.trim();
    final to = _authToController.text.trim();
    final amount = _authAmountController.text.trim();
    final memo = _authMemoController.text.trim();

    final request = DappAuthorizationRequest(
      origin: normalizedOrigin,
      type: _authType,
      message: message.isEmpty ? null : message,
      to: to.isEmpty ? null : to,
      amount: amount.isEmpty ? null : amount,
      domain: domain.isEmpty ? 'evm_plugin' : domain,
      chain: chain.isEmpty ? '1' : chain,
      standard: standard.isEmpty ? 'native' : standard,
      assetId: assetId.isEmpty ? 'NOVO' : assetId,
      memo: memo.isEmpty ? null : memo,
    );
    final inputError = _validateAuthorizationInput(request);
    if (inputError != null) {
      messenger.showSnackBar(SnackBar(content: Text(inputError)));
      return;
    }
    final permissionError = _validateSessionPermission(session, request.type);
    if (permissionError != null) {
      messenger.showSnackBar(SnackBar(content: Text(permissionError)));
      return;
    }
    await _runAuthorizationFlow(
      session: session,
      request: request,
      showSnackBar: true,
      showResultPanel: true,
    );
  }

  String? _validateSessionPermission(
    DappSession session,
    DappAuthorizationType type,
  ) {
    if (type == DappAuthorizationType.signMessage &&
        !session.allowSignMessage) {
      return _t('dapp_err_sign_permission_missing');
    }
    if (type == DappAuthorizationType.sendTransaction &&
        !session.allowSendTransaction) {
      return _t('dapp_err_send_permission_missing');
    }
    return null;
  }

  String? _validateAuthorizationInput(DappAuthorizationRequest request) {
    if (request.type == DappAuthorizationType.signMessage) {
      if ((request.message ?? '').trim().isEmpty) {
        return _t('dapp_err_sign_message_required');
      }
      return null;
    }
    if ((request.to ?? '').trim().isEmpty ||
        (request.amount ?? '').trim().isEmpty) {
      return _t('dapp_err_send_to_amount_required');
    }
    if (request.domain.trim().isEmpty ||
        request.chain.trim().isEmpty ||
        request.standard.trim().isEmpty ||
        request.assetId.trim().isEmpty) {
      return _t('dapp_err_send_domain_chain_standard_asset_required');
    }
    return null;
  }

  Future<DappAuthorizationOutcome?> _runAuthorizationFlow({
    required DappSession session,
    required DappAuthorizationRequest request,
    required bool showSnackBar,
    required bool showResultPanel,
  }) async {
    if (_busy) {
      return null;
    }
    if (mounted) {
      setState(() {
        _busy = true;
      });
    } else {
      _busy = true;
    }
    try {
      final policy = await _policyVault.readPolicy(
        origin: request.origin,
        type: request.type,
      );

      bool approved;
      bool fromPolicy = false;
      final riskHints = _buildRiskHints(request);
      final policyBypassReason = _resolveAutoApprovalBypassReason(
        request: request,
        policy: policy,
      );
      if (policyBypassReason != null) {
        riskHints.add(
          _t('dapp_auth_notice_policy_not_applied', {
            'reason': policyBypassReason,
          }),
        );
      }
      if (policy == DappAuthorizationPolicy.alwaysAllow &&
          policyBypassReason == null) {
        approved = true;
        fromPolicy = true;
      } else if (policy == DappAuthorizationPolicy.alwaysDeny) {
        approved = false;
        fromPolicy = true;
      } else {
        final dialogResult = await _showAuthorizationDialog(
          session: session,
          request: request,
          riskHints: riskHints,
        );
        if (!mounted || dialogResult == null) {
          return null;
        }
        approved = dialogResult.approved;
        if (dialogResult.rememberScope != _RememberDecisionScope.once) {
          final ttl =
              dialogResult.rememberScope == _RememberDecisionScope.tenMinutes
              ? _rememberPolicyTtl
              : null;
          await _policyVault.writePolicy(
            origin: request.origin,
            type: request.type,
            policy: approved
                ? DappAuthorizationPolicy.alwaysAllow
                : DappAuthorizationPolicy.alwaysDeny,
            ttl: ttl,
          );
        }
      }
      if (!mounted) {
        return null;
      }

      final now = DateTime.now().toLocal().toIso8601String();
      Map<String, dynamic>? execution;
      String? deniedReason;
      if (approved) {
        final unlocked = await SensitiveActionGuard.ensureUnlocked(
          context: context,
          unlockVault: _unlockVault,
          actionLabel: _t('dapp_auth_execute_action'),
        );
        if (!unlocked) {
          approved = false;
          fromPolicy = false;
          deniedReason = _t('dapp_auth_local_unlock_failed');
        } else {
          try {
            execution = await _executeAuthorizedRequest(request);
          } catch (e) {
            execution = <String, dynamic>{
              'status': 'failed',
              'error': e.toString(),
            };
          }
        }
      }

      final outcome = DappAuthorizationOutcome(
        timeIso8601: now,
        request: request,
        dapp: session.displayName,
        approved: approved,
        policyApplied: fromPolicy,
        execution: execution,
        message: approved
            ? null
            : (deniedReason ?? _t('dapp_auth_result_message_rejected')),
        policyNote: fromPolicy
            ? _t('dapp_auth_policy_auto')
            : (policyBypassReason == null
                  ? null
                  : _t('dapp_auth_policy_bypass', {
                      'reason': policyBypassReason,
                    })),
      );
      if (showResultPanel && mounted) {
        setState(() {
          _authorizationResult = _prettyJson(outcome.toJson());
          _authorizationResultHistory.insert(
            0,
            _authorizationResult,
          );
          if (_authorizationResultHistory.length >
              _authorizationResultHistoryLimit) {
            _authorizationResultHistory.removeLast();
          }
        });
      }
      final callbackEvent = _callbackBridge.dispatchAuthorizationOutcome(
        outcome,
      );
      await _outboxVault.enqueueEvent(callbackEvent);
      await _refreshOutboxCounters();
      if (widget._autoDispatchCallbackOutbox) {
        await _dispatchPendingCallbacks(
          origin: request.origin,
          silent: true,
          trigger: 'authorization_auto_dispatch',
        );
      }
      widget._onAuthorizationResolved?.call(outcome);
      if (showSnackBar && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              approved
                  ? _t('dapp_auth_result_authorized')
                  : _t('dapp_auth_result_rejected'),
            ),
          ),
        );
      }
      return outcome;
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      } else {
        _busy = false;
      }
    }
  }

  Future<Map<String, dynamic>> _handleWebviewWalletRequest(
    String pageUrl,
    Map<String, dynamic> payload,
  ) async {
    String normalizedOrigin;
    try {
      normalizedOrigin = _vault.normalizeOrigin(pageUrl);
    } catch (e) {
      return _bridgeError(
        code: DappBridgeErrorCode.invalidOrigin,
        message: _t('dapp_bridge_err_invalid_origin', {'error': e.toString()}),
      );
    }
    final session = _findSessionByOrigin(normalizedOrigin);
    if (session == null) {
      return _bridgeError(
        code: DappBridgeErrorCode.sessionNotFound,
        message: _t('dapp_bridge_err_session_not_found'),
      );
    }

    final method = _normalizeBridgeMethod((payload['method'] ?? '').toString());
    if (method == null) {
      return _bridgeError(
        code: DappBridgeErrorCode.unsupportedMethod,
        message: _t('dapp_bridge_err_unsupported_method', {
          'method': (payload['method'] ?? '-').toString(),
        }),
      );
    }
    if (method == 'connect') {
      final account = await _accountVault.readAccount();
      return _bridgeSuccess(<String, dynamic>{
        'connected': true,
        'origin': session.origin,
        'dapp': session.displayName,
        'permissions': <String, bool>{
          'sign_message': session.allowSignMessage,
          'send_transaction': session.allowSendTransaction,
        },
        if (account != null) 'address': account.address,
      });
    }
    if (method == 'get_capabilities') {
      return _bridgeSuccess(
        buildDappBridgeCapabilities(
          allowSignMessage: session.allowSignMessage,
          allowSendTransaction: session.allowSendTransaction,
        ),
      );
    }

    final paramsRaw = payload['params'];
    final params = paramsRaw is Map
        ? Map<String, dynamic>.from(paramsRaw)
        : <String, dynamic>{};
    final request = _buildBridgeAuthorizationRequest(
      origin: normalizedOrigin,
      method: method,
      params: params,
    );
    if (request == null) {
      return _bridgeError(
        code: DappBridgeErrorCode.invalidParams,
        message: _t('dapp_bridge_err_invalid_params'),
      );
    }
    final permissionError = _validateSessionPermission(session, request.type);
    if (permissionError != null) {
      return _bridgeError(
        code: DappBridgeErrorCode.permissionDenied,
        message: permissionError,
      );
    }
    final inputError = _validateAuthorizationInput(request);
    if (inputError != null) {
      return _bridgeError(
        code: DappBridgeErrorCode.invalidParams,
        message: inputError,
      );
    }

    final outcome = await _runAuthorizationFlow(
      session: session,
      request: request,
      showSnackBar: false,
      showResultPanel: true,
    );
    if (outcome == null) {
      return _bridgeError(
        code: DappBridgeErrorCode.authFlowAborted,
        message: _t('dapp_bridge_err_flow_aborted'),
      );
    }
    if (outcome.approved) {
      final executionStatus = (outcome.execution?['status'] ?? '')
          .toString()
          .trim()
          .toLowerCase();
      if (executionStatus == 'failed') {
        return _bridgeError(
          code: DappBridgeErrorCode.executionFailed,
          message:
              (outcome.execution?['error'] ??
                      _t('dapp_bridge_err_execution_failed'))
                  .toString(),
          data: <String, dynamic>{'outcome': outcome.toJson()},
        );
      }
      return _bridgeSuccess(outcome.toJson());
    }
    return _bridgeError(
      code: DappBridgeErrorCode.userRejected,
      message: outcome.message ?? _t('dapp_bridge_err_request_rejected'),
      data: <String, dynamic>{'outcome': outcome.toJson()},
    );
  }

  Future<Map<String, dynamic>> _buildWebviewBridgeStateSnapshot(
    String pageUrl,
  ) async {
    String normalizedOrigin;
    try {
      normalizedOrigin = _vault.normalizeOrigin(pageUrl);
    } catch (_) {
      return const <String, dynamic>{'connected': false};
    }
    final session = _findSessionByOrigin(normalizedOrigin);
    if (session == null) {
      return <String, dynamic>{'connected': false, 'origin': normalizedOrigin};
    }
    final account = await _accountVault.readAccount();
    return <String, dynamic>{
      'connected': true,
      'origin': session.origin,
      if (account != null) 'address': account.address,
      'capabilities': buildDappBridgeCapabilities(
        allowSignMessage: session.allowSignMessage,
        allowSendTransaction: session.allowSendTransaction,
      ),
    };
  }

  Map<String, dynamic> _bridgeSuccess(dynamic result) {
    return <String, dynamic>{'ok': true, 'result': result};
  }

  Map<String, dynamic> _bridgeError({
    required String code,
    required String message,
    Map<String, dynamic>? data,
  }) {
    return <String, dynamic>{
      'ok': false,
      'error': <String, dynamic>{
        'code': code,
        'message': message,
        if (data != null) 'data': data,
      },
    };
  }

  String? _normalizeBridgeMethod(String value) {
    final raw = value.trim();
    if (raw.isEmpty) {
      return null;
    }
    final normalized = raw.toLowerCase();
    if (normalized == 'connect') {
      return 'connect';
    }
    if (normalized == 'get_capabilities' ||
        normalized == 'getcapabilities' ||
        normalized == 'capabilities') {
      return 'get_capabilities';
    }
    if (normalized == 'sign_message' || normalized == 'signmessage') {
      return 'sign_message';
    }
    if (normalized == 'send_transaction' || normalized == 'sendtransaction') {
      return 'send_transaction';
    }
    return null;
  }

  DappAuthorizationRequest? _buildBridgeAuthorizationRequest({
    required String origin,
    required String method,
    required Map<String, dynamic> params,
  }) {
    if (method == 'sign_message') {
      final message = (params['message'] ?? params['data'] ?? '')
          .toString()
          .trim();
      return DappAuthorizationRequest(
        origin: origin,
        type: DappAuthorizationType.signMessage,
        message: message,
      );
    }
    if (method != 'send_transaction') {
      return null;
    }
    final to = (params['to'] ?? '').toString().trim();
    final amount = (params['amount'] ?? '').toString().trim();
    final domain = (params['domain'] ?? 'evm_plugin').toString().trim();
    final chain = (params['chain'] ?? params['chainId'] ?? '1')
        .toString()
        .trim();
    final standard = (params['standard'] ?? 'native').toString().trim();
    final assetId = (params['assetId'] ?? params['asset'] ?? 'NOVO')
        .toString()
        .trim();
    final memo = (params['memo'] ?? '').toString().trim();
    return DappAuthorizationRequest(
      origin: origin,
      type: DappAuthorizationType.sendTransaction,
      to: to,
      amount: amount,
      domain: domain.isEmpty ? 'evm_plugin' : domain,
      chain: chain.isEmpty ? '1' : chain,
      standard: standard.isEmpty ? 'native' : standard,
      assetId: assetId.isEmpty ? 'NOVO' : assetId,
      memo: memo.isEmpty ? null : memo,
    );
  }

  Future<Map<String, dynamic>> _executeAuthorizedRequest(
    DappAuthorizationRequest request,
  ) {
    switch (request.type) {
      case DappAuthorizationType.signMessage:
        return _executeSignMessage(request);
      case DappAuthorizationType.sendTransaction:
        return _executeSendTransaction(request);
    }
  }

  Future<Map<String, dynamic>> _executeSignMessage(
    DappAuthorizationRequest request,
  ) async {
    final account = await _accountVault.readAccount();
    if (account != null) {
      await _ensureSignerAlignedWithAccount(account);
    }
    final signerMaterial = await _readSignerMaterial();
    final message = request.message ?? '';
    final unsignedPayload = base64Encode(utf8.encode(message));
    final address = account?.address ?? _zeroAddress;
    final signIntentId = 'dapp_sign_${DateTime.now().millisecondsSinceEpoch}';
    final signer = createTransferSignerFromLocalSecret(
      keyId: signerMaterial.keyId,
      algorithm: signerMaterial.algorithm,
      chainId: request.chain,
      keyDomain: request.domain,
      addressHint: address,
      secret: signerMaterial.secretB64,
      secretIsBase64: true,
      preferAoem: _signerStrategy != SignerStrategy.localOnly,
      allowLocalFallback: _signerStrategy != SignerStrategy.aoemOnly,
    );
    final signResult = await Future<TransferSignResult>.value(
      signer(
        TransferSignRequest(
          domain: request.domain,
          chain: request.chain,
          unsignedPayload: unsignedPayload,
          signIntentId: signIntentId,
          transfer: AssetTransferInput(
            domain: request.domain,
            chain: request.chain,
            standard: request.standard,
            assetId: request.assetId,
            from: address,
            to: request.to ?? address,
            amount: request.amount ?? '0',
            memo: request.memo,
          ),
        ),
      ),
    );

    return <String, dynamic>{
      'status': 'signed',
      'signerMode': signResult.signerMode,
      'keyId': signerMaterial.keyId,
      'algorithm': signerMaterial.algorithm,
      'signIntentId': signIntentId,
      'signature': signResult.signature,
      'signaturePreview': _preview(signResult.signature ?? ''),
      'messagePreview': _preview(message),
      'messageBase64': unsignedPayload,
    };
  }

  Future<Map<String, dynamic>> _executeSendTransaction(
    DappAuthorizationRequest request,
  ) async {
    final account = await _ensureBoundAccountForExecution();
    final signerMaterial = await _readSignerMaterial();
    final transfer = AssetTransferInput(
      domain: request.domain,
      chain: request.chain,
      standard: request.standard,
      assetId: request.assetId,
      from: account.address,
      to: request.to!,
      amount: request.amount!,
      memo: request.memo,
    );
    final signer = createTransferSignerFromLocalSecret(
      keyId: signerMaterial.keyId,
      algorithm: signerMaterial.algorithm,
      chainId: transfer.chain,
      keyDomain: transfer.domain,
      addressHint: account.address,
      secret: signerMaterial.secretB64,
      secretIsBase64: true,
      preferAoem: _signerStrategy != SignerStrategy.localOnly,
      allowLocalFallback: _signerStrategy != SignerStrategy.aoemOnly,
    );
    final result = await _sdk.walletTransferWithSigner(
      transfer: transfer,
      signer: signer,
      waitForFinal: (_sdk.endpoint ?? '').trim().isNotEmpty,
      pollIntervalMs: 1500,
      maxPolls: 20,
    );
    return <String, dynamic>{
      'status': 'submitted',
      'from': transfer.from,
      'to': transfer.to,
      'domain': transfer.domain,
      'chain': transfer.chain,
      'asset': transfer.assetId,
      'amount': transfer.amount,
      'txHash': result.submit.txHash,
      'submitStatus': result.submit.status,
      'finalStatus': result.finalStatus?.status,
      'signerMode': result.sign.signerMode,
    };
  }

  Future<WalletAccountProfile> _ensureBoundAccountForExecution() async {
    final account = await _accountVault.readAccount();
    if (account == null) {
      throw StateError(_t('dapp_no_account_for_execution'));
    }
    await _ensureSignerAlignedWithAccount(account);
    return account;
  }

  Future<void> _ensureSignerAlignedWithAccount(
    WalletAccountProfile account,
  ) async {
    final signerKeyId = await _signerVault.readKeyId();
    final signerSecret = await _signerVault.readSecretBase64();
    final expectedKeyId = AccountSignerBinding.buildSignerKeyId(
      account.address,
    );
    final expectedSecret = AccountSignerBinding.privateKeyHexToBase64(
      account.privateKeyHex,
    );
    if (signerKeyId == expectedKeyId && signerSecret == expectedSecret) {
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
  }

  Future<({String keyId, String algorithm, String secretB64})>
  _readSignerMaterial() async {
    final keyId = await _signerVault.readKeyId();
    var algorithm = await _signerVault.readAlgorithm();
    if (_signerStrategy == SignerStrategy.aoemOnly &&
        algorithm.trim().toLowerCase() != 'mldsa') {
      algorithm = 'mldsa';
      await _signerVault.writeAlgorithm(algorithm);
    }
    final secretB64 = await _signerVault.getOrCreateSecretBase64();
    return (keyId: keyId, algorithm: algorithm, secretB64: secretB64);
  }

  String _preview(String text) {
    if (text.length <= 36) {
      return text;
    }
    return '${text.substring(0, 16)}...${text.substring(text.length - 16)}';
  }

  String _prettyJson(dynamic value) {
    try {
      return const JsonEncoder.withIndent('  ').convert(value);
    } catch (_) {
      return value.toString();
    }
  }

  void _clearCallbackEvents() {
    _callbackBridge.clear();
    setState(() {
      _callbackEvents = const <DappCallbackEvent>[];
    });
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(_t('dapp_callback_toast_cleared'))));
  }

  Future<void> _markLatestPendingCallbackDelivered() async {
    final pending = await _outboxVault.readPending(limit: 1);
    if (pending.isEmpty) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_t('dapp_callback_toast_no_pending'))),
      );
      return;
    }
    await _outboxVault.markDelivered(pending.first.event.id);
    await _refreshOutboxCounters();
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(_t('dapp_callback_toast_marked_latest'))),
    );
  }

  Future<void> _clearCallbackOutbox() async {
    await _outboxVault.clear();
    await _refreshOutboxCounters();
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(_t('dapp_callback_toast_outbox_cleared'))),
    );
  }

  Future<void> _dispatchPendingCallbacks({
    String? origin,
    bool silent = false,
    String trigger = 'manual_dispatch',
  }) async {
    if (_dispatchBusy) {
      return;
    }
    final connector = _callbackConnector;
    if (connector == null) {
      if (!silent && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_t('dapp_callback_toast_connector_missing'))),
        );
      }
      return;
    }
    if (mounted) {
      setState(() {
        _dispatchBusy = true;
      });
    } else {
      _dispatchBusy = true;
    }
    try {
      final dispatcher = DappCallbackOutboxDispatcher(
        outboxVault: _outboxVault,
        connector: connector,
      );
      final report = await dispatcher.dispatchPending(
        origin: origin,
        limit: 20,
      );
      await _refreshOutboxCounters();
      if (!mounted) {
        return;
      }
      setState(() {
        _dispatchResult = _prettyJson(<String, dynamic>{
          'time': DateTime.now().toLocal().toIso8601String(),
          'trigger': trigger,
          if (origin != null && origin.trim().isNotEmpty)
            'origin': origin.trim(),
          ...report.toJson(),
        });
      });
      if (!silent) {
        final summary = report.attempted == 0
            ? _t('dapp_dispatch_summary_empty')
            : _t('dapp_dispatch_summary', {
                'delivered': report.delivered.toString(),
                'failed': report.failed.toString(),
              });
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(summary)));
      }
    } finally {
      if (mounted) {
        setState(() {
          _dispatchBusy = false;
        });
      } else {
        _dispatchBusy = false;
      }
    }
  }

  String _buildCallbackSummary(DappCallbackEvent event) {
    final decision = event.payload['decision']?.toString() ?? '-';
    final requestType = event.payload['requestType']?.toString() ?? '-';
    return '$requestType / $decision';
  }

  String _formatCallbackEventTime(String createdAtIso8601) {
    final parsed = DateTime.tryParse(createdAtIso8601);
    if (parsed == null) {
      return '';
    }
    final localTime = parsed.toLocal();
    final h = localTime.hour.toString().padLeft(2, '0');
    final m = localTime.minute.toString().padLeft(2, '0');
    final s = localTime.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  Color _callbackDecisionColor(DappCallbackEvent event) {
    final decision = (event.payload['decision']?.toString() ?? '').toLowerCase();
    if (decision.contains('approved') || decision.contains('同意')) {
      return AppTheme.successColor;
    }
    if (decision.contains('rejected') || decision.contains('拒绝')) {
      return AppTheme.errorColor;
    }
    return AppTheme.warningColor;
  }

  Widget _buildCallbackEventTile(int index) {
    final event = _callbackEvents[index];
    final chipColor = _callbackDecisionColor(event);
    final eventTime = _formatCallbackEventTime(event.createdAtIso8601);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: chipColor.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: chipColor.withValues(alpha: 0.18)),
      ),
      child: ListTile(
        key: ValueKey<String>('dappCallbackEvent_$index'),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 6,
        ),
        leading: Icon(
          Icons.receipt_long_outlined,
          color: chipColor,
        ),
        title: Text(
          '${event.topic.label}: ${event.payload['requestType']?.toString() ?? '-'}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${_buildCallbackSummary(event)}\n${event.origin}${eventTime.isNotEmpty ? ' • $eventTime' : ''}',
        ),
        trailing: Icon(
          Icons.chevron_right,
          color: chipColor.withValues(alpha: 0.7),
        ),
      ),
    );
  }

  Widget _buildSessionTile(DappSession session) {
    final accentColor =
        session.allowSignMessage || session.allowSendTransaction
            ? AppTheme.successColor
            : AppTheme.warningColor;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.black.withValues(alpha: 0.08)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ListTile(
        key: ValueKey<String>('dappSession_${session.origin}'),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        leading: CircleAvatar(
          backgroundColor: accentColor.withValues(alpha: 0.12),
          child: Icon(Icons.language_rounded, color: accentColor, size: 18),
        ),
        title: Text(
          session.displayName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const SizedBox(height: 4),
            Text(session.origin),
            const SizedBox(height: AppTheme.contentGap),
            _buildPolicySummary(session),
            const SizedBox(height: AppTheme.contentGap),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: <Widget>[
                FilterChip(
                  label: Text(_t('dapp_nav_allow_sign')),
                  selected: session.allowSignMessage,
                  onSelected: _busy
                      ? null
                      : (bool value) {
                          _updateSessionPermissions(
                            session,
                            allowSignMessage: value,
                          );
                        },
                ),
                FilterChip(
                  label: Text(_t('dapp_nav_allow_send')),
                  selected: session.allowSendTransaction,
                  onSelected: _busy
                      ? null
                      : (bool value) {
                          _updateSessionPermissions(
                            session,
                            allowSendTransaction: value,
                          );
                        },
                ),
              ],
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            IconButton(
              key: ValueKey<String>(
                'dappOpenWebview_${session.origin}',
              ),
              tooltip: _t('dapp_nav_open'),
              icon: const Icon(Icons.open_in_browser_outlined),
              onPressed: _busy ? null : () => _openDappWebview(session),
            ),
            IconButton(
              key: ValueKey<String>(
                'dappClearPolicy_${session.origin}',
              ),
              tooltip: _t('dapp_nav_clear_policy'),
              icon: const Icon(Icons.gpp_bad_outlined),
              onPressed: _busy ? null : () => _clearAuthorizationPolicies(session),
            ),
            IconButton(
              key: ValueKey<String>(
                'dappDisconnect_${session.origin}',
              ),
              tooltip: _t('dapp_nav_disconnect'),
              icon: const Icon(Icons.link_off_outlined),
              onPressed: _busy ? null : () => _disconnectDapp(session),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecommendedDappTile((String, String) dapp) {
    final String name = dapp.$1;
    final String url = dapp.$2;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.black.withValues(alpha: 0.08)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        title: Text(
          name,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(url),
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          _nameController.text = name;
          _urlController.text = url;
        },
      ),
    );
  }

  Widget _buildAuthorizationResultTile(int index, String payload) {
    final lines = payload.split('\n');
    final preview = lines.isNotEmpty ? lines.first : payload;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.black.withValues(alpha: 0.08)),
      ),
      child: ExpansionTile(
        key: ValueKey<String>('dappAuthResultItem_$index'),
        tilePadding: const EdgeInsets.symmetric(horizontal: 8),
        leading: Icon(Icons.receipt_long_outlined, color: AppTheme.successColor),
        title: Text(
          '${index + 1}. ${preview.substring(0, preview.length.clamp(0, 40))}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
        ),
        collapsedTextColor: Theme.of(context).textTheme.bodyMedium?.color,
        textColor: Theme.of(context).textTheme.titleSmall?.color,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(
              left: 16,
              right: 16,
              bottom: 12,
            ),
            child: XonovoCodeBlock(
              content: payload,
              maxLines: 20,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  String? _resolveAutoApprovalBypassReason({
    required DappAuthorizationRequest request,
    required DappAuthorizationPolicy policy,
  }) {
    if (policy != DappAuthorizationPolicy.alwaysAllow) {
      return null;
    }
    if (request.type != DappAuthorizationType.sendTransaction) {
      return null;
    }

    final amountText = (request.amount ?? '').trim();
    final amount = double.tryParse(amountText);
    if (amount == null) {
      return _t('dapp_amount_format_invalid');
    }
    if (amount > _sendTxAutoApproveMaxAmount) {
      return _t('dapp_amount_exceed_auto_approve_max', {
        'amount': amountText,
        'max': _sendTxAutoApproveMaxAmount.toString(),
      });
    }
    return null;
  }

  Future<_AuthorizationDialogResult?> _showAuthorizationDialog({
    required DappSession session,
    required DappAuthorizationRequest request,
    required List<String> riskHints,
  }) {
    return showDialog<_AuthorizationDialogResult>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        _RememberDecisionScope rememberScope = _RememberDecisionScope.once;
        return AlertDialog(
          title: Text(_t('dapp_auth_title')),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  '${_t('dapp_auth_orient_domain_label')}${session.displayName}',
                ),
                Text('${_t('dapp_auth_request_source')}: ${request.origin}'),
                Text(
                  '${_t('dapp_auth_type_prefix')}${_authorizationTypeLabel(request.type)}',
                ),
                const SizedBox(height: AppTheme.contentGap),
                if (request.type == DappAuthorizationType.signMessage)
                  Text('${_t('dapp_auth_message_prefix')}${request.message}')
                else ...<Widget>[
                  Text('${_t('dapp_auth_domain_prefix')}${request.domain}'),
                  Text('${_t('dapp_auth_to_prefix')}${request.to}'),
                  Text('${_t('dapp_auth_amount_prefix')}${request.amount}'),
                  Text('${_t('dapp_auth_chain_prefix')}${request.chain}'),
                  Text('${_t('dapp_auth_standard_prefix')}${request.standard}'),
                  Text('${_t('dapp_auth_asset_prefix')}${request.assetId}'),
                  if (request.memo != null && request.memo!.trim().isNotEmpty)
                    Text(
                      '${_t('dapp_auth_request_memo_label')}: ${request.memo}',
                    ),
                ],
                const SizedBox(height: AppTheme.contentGap),
                Text(
                  _t('dapp_auth_risk'),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: AppTheme.contentGap),
                for (final hint in riskHints) Text('• $hint'),
                const SizedBox(height: AppTheme.contentGap),
                StatefulBuilder(
                  builder: (BuildContext context, StateSetter setDialogState) {
                    return DropdownButtonFormField<_RememberDecisionScope>(
                      key: const Key('dappAuthRememberScopeField'),
                      initialValue: rememberScope,
                      decoration: InputDecoration(
                        labelText: _t('dapp_auth_remember_scope_label'),
                      ),
                      items: _RememberDecisionScope.values
                          .map(
                            (scope) => DropdownMenuItem<_RememberDecisionScope>(
                              value: scope,
                              child: Text(_rememberDecisionScopeLabel(scope)),
                            ),
                          )
                          .toList(),
                      onChanged: (_RememberDecisionScope? value) {
                        if (value == null) {
                          return;
                        }
                        setDialogState(() {
                          rememberScope = value;
                        });
                      },
                    );
                  },
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(
                _AuthorizationDialogResult(
                  approved: false,
                  rememberScope: rememberScope,
                ),
              ),
              child: Text(_t('btn_reject')),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(
                _AuthorizationDialogResult(
                  approved: true,
                  rememberScope: rememberScope,
                ),
              ),
              child: Text(_t('btn_agree')),
            ),
          ],
        );
      },
    );
  }

  List<String> _buildRiskHints(DappAuthorizationRequest request) {
    final hints = <String>[_t('dapp_hint_base_origin_phishing')];
    if (request.type == DappAuthorizationType.signMessage) {
      final message = request.message ?? '';
      final lowerMessage = message.toLowerCase();
      if (message.startsWith('0x') && message.length > 66) {
        hints.add(_t('dapp_hint_hex_message'));
      }
      if (message.length > 280) {
        hints.add(_t('dapp_hint_long_message'));
      }
      if (lowerMessage.contains('approve') ||
          lowerMessage.contains('permit') ||
          lowerMessage.contains('delegate') ||
          lowerMessage.contains('allowance') ||
          lowerMessage.contains('授权')) {
        hints.add(_t('dapp_hint_auth_keyword'));
      }
      return hints;
    }

    final to = (request.to ?? '').trim();
    final amountText = (request.amount ?? '').trim();
    if (request.domain.trim().isEmpty || request.chain.trim().isEmpty) {
      hints.add(_t('dapp_hint_domain_or_chain_empty'));
    }
    if (request.assetId.trim().isEmpty) {
      hints.add(_t('dapp_hint_asset_empty'));
    }
    final isAddressValid = RegExp(r'^0x[a-fA-F0-9]{40}$').hasMatch(to);
    if (!isAddressValid) {
      hints.add(_t('dapp_hint_target_address_invalid'));
    }
    if (to.toLowerCase() == _zeroAddress) {
      hints.add(_t('dapp_hint_zero_address_risk'));
    }
    final amount = double.tryParse(amountText);
    if (amount == null) {
      hints.add(_t('dapp_hint_amount_format'));
    } else {
      if (amount <= 0) {
        hints.add(_t('dapp_hint_amount_positive'));
      }
      if (amount >= 100) {
        hints.add(_t('dapp_hint_amount_large'));
      }
    }
    return hints;
  }

  Future<({DappAuthorizationPolicy sign, DappAuthorizationPolicy tx})>
  _readPolicyPair(String origin) async {
    final sign = await _policyVault.readPolicy(
      origin: origin,
      type: DappAuthorizationType.signMessage,
    );
    final tx = await _policyVault.readPolicy(
      origin: origin,
      type: DappAuthorizationType.sendTransaction,
    );
    return (sign: sign, tx: tx);
  }

  Widget _buildPolicySummary(DappSession session) {
    return FutureBuilder<
      ({DappAuthorizationPolicy sign, DappAuthorizationPolicy tx})
    >(
      future: _readPolicyPair(session.origin),
      builder:
          (
            BuildContext context,
            AsyncSnapshot<
              ({DappAuthorizationPolicy sign, DappAuthorizationPolicy tx})
            >
            snapshot,
          ) {
            if (!snapshot.hasData) {
              return Text(_t('dapp_auth_policy_loading'));
            }
            final pair = snapshot.data!;
            return Text(
              _t('dapp_auth_policy_summary', {
                'signLabel': pair.sign.localizedLabel(AppStrings.of(context)),
                'sendTxLabel': pair.tx.localizedLabel(AppStrings.of(context)),
              }),
            );
          },
    );
  }

  String _authorizationTypeLabel(DappAuthorizationType type) {
    switch (type) {
      case DappAuthorizationType.signMessage:
        return _t('dapp_auth_request_type_sign_message');
      case DappAuthorizationType.sendTransaction:
        return _t('dapp_auth_request_type_send_transaction');
    }
  }

  String _rememberDecisionScopeLabel(_RememberDecisionScope scope) {
    switch (scope) {
      case _RememberDecisionScope.once:
        return _t('dapp_remember_once');
      case _RememberDecisionScope.tenMinutes:
        return _t('dapp_remember_10m');
      case _RememberDecisionScope.forever:
        return _t('dapp_remember_forever');
    }
  }

  @override
  Widget build(BuildContext context) {
    final rememberedApprovalGroups = _buildRememberedApprovalGroups();
    return ListView(
      padding: AppTheme.pagePadding,
      children: <Widget>[
        XonovoSectionHeader(
          title: _t('dapp_hub_title'),
          subtitle: _t('dapp_hub_subtitle'),
        ),
        const SizedBox(height: AppTheme.sectionGap),
        XonovoSectionCard(
          key: const Key('dappNavigationPolicyCard'),
          title: _t('dapp_nav_webview_title'),
          children: <Widget>[
            Text(_t('dapp_nav_help_hosts')),
            const SizedBox(height: AppTheme.contentGap),
            Text(
              _t('dapp_nav_help_ttl', {
                'minutes': _crossOriginRememberTtl.inMinutes.toString(),
              }),
            ),
            const SizedBox(height: AppTheme.contentGap),
            Text(_t('dapp_nav_help_refresh')),
            const SizedBox(height: AppTheme.contentGap),
            Text(
              _t('dapp_nav_current_count', {
                'count': _allowedCrossOriginHosts.length.toString(),
              }),
              key: const Key('dappNavWhitelistCountText'),
            ),
            const SizedBox(height: AppTheme.contentGap),
            Text(
              _t('dapp_nav_remember_count', {
                'count': _rememberedCrossOriginApprovals.length.toString(),
              }),
              key: const Key('dappNavRememberCountText'),
            ),
            const SizedBox(height: AppTheme.contentGap),
            Text(
              _t('dapp_nav_remember_group_count', {
                'count': rememberedApprovalGroups.length.toString(),
              }),
              key: const Key('dappNavRememberGroupCountText'),
            ),
            const SizedBox(height: AppTheme.contentGap),
            if (_rememberedCrossOriginApprovals.isEmpty)
              XonovoEmptyState(
                key: const Key('dappNavRememberEmptyText'),
                text: _t('dapp_nav_remember_empty'),
                icon: Icons.rule,
              )
            else
              for (final group in rememberedApprovalGroups) ...<Widget>[
                Padding(
                  padding: const EdgeInsets.only(top: 2, bottom: 4),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          group.origin,
                          key: ValueKey<String>(
                            'dappNavRememberOrigin_${group.origin}',
                          ),
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                      ),
                      Text('(${group.approvals.length})'),
                      const SizedBox(width: AppTheme.contentGap),
                      TextButton(
                        key: ValueKey<String>(
                          'dappNavRememberClearOrigin_${group.origin}',
                        ),
                        onPressed: _navigationPolicyBusy
                            ? null
                            : () =>
                                  _clearRememberedCrossOriginApprovalsForOrigin(
                                    group.origin,
                                  ),
                        child: Text(_t('dapp_nav_remember_clear_origin')),
                      ),
                    ],
                  ),
                ),
                for (final approval in group.approvals)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.02),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.black.withValues(alpha: 0.06),
                      ),
                    ),
                    child: ListTile(
                      key: ValueKey<String>(
                        'dappNavRememberItem_${approval.sessionOrigin}|${approval.targetHost}',
                      ),
                      contentPadding: const EdgeInsets.only(
                        left: AppTheme.contentGap,
                        right: 0,
                      ),
                      leading: const Icon(Icons.alarm_outlined),
                      title: Text(
                        approval.targetHost,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        _formatRememberedApprovalRemain(approval.expiresAtUtc),
                      ),
                      trailing: IconButton(
                        key: ValueKey<String>(
                          'dappNavRememberDelete_${approval.sessionOrigin}|${approval.targetHost}',
                        ),
                        tooltip: _t('dapp_nav_remember_delete'),
                        onPressed: _navigationPolicyBusy
                            ? null
                            : () => _removeRememberedCrossOriginApproval(
                              approval,
                            ),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ),
                  ),
              ],
            const SizedBox(height: AppTheme.contentGap),
            TextField(
              key: const Key('dappNavWhitelistField'),
              controller: _crossOriginHostsController,
              minLines: 4,
              maxLines: 8,
              decoration: InputDecoration(
                labelText: _t('dapp_nav_host_field_label'),
                hintText: _t('dapp_nav_host_placeholder'),
              ),
            ),
            const SizedBox(height: AppTheme.contentGap),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                FilledButton.icon(
                  key: const Key('dappNavWhitelistSaveButton'),
                  onPressed: _navigationPolicyBusy
                      ? null
                      : _saveNavigationPolicy,
                  icon: const Icon(Icons.save_outlined),
                  label: Text(
                    _navigationPolicyBusy
                        ? _t('dapp_nav_saveing')
                        : _t('dapp_nav_save'),
                  ),
                ),
                OutlinedButton.icon(
                  key: const Key('dappNavWhitelistResetButton'),
                  onPressed: _navigationPolicyBusy
                      ? null
                      : _restoreDefaultNavigationPolicy,
                  icon: const Icon(Icons.restart_alt_outlined),
                  label: Text(_t('dapp_nav_reset')),
                ),
                OutlinedButton.icon(
                  key: const Key('dappNavWhitelistClearRememberButton'),
                  onPressed: _navigationPolicyBusy
                      ? null
                      : _clearRememberedCrossOriginApprovals,
                  icon: const Icon(Icons.history_toggle_off_outlined),
                  label: Text(_t('dapp_nav_clear_remember')),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: AppTheme.sectionGap),
        XonovoSectionCard(
          title: _t('dapp_connect_title'),
          children: <Widget>[
            TextField(
              key: const Key('dappConnectNameField'),
              controller: _nameController,
              decoration: InputDecoration(labelText: _t('field_origin')),
            ),
            const SizedBox(height: AppTheme.contentGap),
            TextField(
              key: const Key('dappConnectUrlField'),
              controller: _urlController,
              decoration: InputDecoration(
                labelText: _t('field_url'),
                hintText: 'https://app.example.com',
              ),
            ),
            const SizedBox(height: AppTheme.contentGap),
            FilledButton.icon(
              key: const Key('dappConnectButton'),
              onPressed: _busy ? null : _connectDapp,
              icon: const Icon(Icons.link_outlined),
              label: Text(_t('dapp_connect_title')),
            ),
          ],
        ),
        const SizedBox(height: AppTheme.sectionGap),
        XonovoSectionCard(
          title: _t('dapp_sessions_title'),
          children: <Widget>[
            if (_sessions.isEmpty)
              XonovoEmptyState(
                text: _t('dapp_no_session'),
                icon: Icons.power_off_outlined,
              )
            else
              for (final session in _sessions) _buildSessionTile(session),
          ],
        ),
        const SizedBox(height: AppTheme.sectionGap),
        XonovoSectionCard(
          key: const Key('dappAuthCard'),
          title: _t('dapp_auth_simulate_title'),
          children: <Widget>[
            TextField(
              key: const Key('dappAuthOriginField'),
              controller: _authOriginController,
              decoration: InputDecoration(
                labelText: _t('dapp_toast_input_request_origin'),
                hintText: 'https://app.example.com',
              ),
            ),
            const SizedBox(height: AppTheme.contentGap),
            DropdownButtonFormField<DappAuthorizationType>(
              initialValue: _authType,
              decoration: InputDecoration(labelText: _t('dapp_auth_type')),
              items: DappAuthorizationType.values
                  .map(
                    (type) => DropdownMenuItem<DappAuthorizationType>(
                      value: type,
                      child: Text(_authorizationTypeLabel(type)),
                    ),
                  )
                  .toList(),
              onChanged: (DappAuthorizationType? value) {
                if (value == null) {
                  return;
                }
                setState(() {
                  _authType = value;
                });
              },
            ),
            const SizedBox(height: AppTheme.contentGap),
            if (_authType == DappAuthorizationType.signMessage)
              TextField(
                key: const Key('dappAuthMessageField'),
                controller: _authMessageController,
                minLines: 2,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: _t('dapp_auth_request_message_label'),
                  hintText: 'I am signing this request...',
                ),
              )
            else ...<Widget>[
              TextField(
                key: const Key('dappAuthDomainField'),
                controller: _authDomainController,
                decoration: InputDecoration(
                  labelText: _t('dapp_auth_request_domain_label'),
                ),
              ),
              const SizedBox(height: AppTheme.contentGap),
              TextField(
                key: const Key('dappAuthChainField'),
                controller: _authChainController,
                decoration: InputDecoration(
                  labelText: _t('dapp_auth_request_chain_label'),
                ),
              ),
              const SizedBox(height: AppTheme.contentGap),
              TextField(
                key: const Key('dappAuthStandardField'),
                controller: _authStandardController,
                decoration: InputDecoration(
                  labelText: _t('dapp_auth_request_standard_label'),
                ),
              ),
              const SizedBox(height: AppTheme.contentGap),
              TextField(
                key: const Key('dappAuthAssetField'),
                controller: _authAssetController,
                decoration: InputDecoration(
                  labelText: _t('dapp_auth_request_asset_label'),
                ),
              ),
              const SizedBox(height: AppTheme.contentGap),
              TextField(
                key: const Key('dappAuthToField'),
                controller: _authToController,
                decoration: InputDecoration(
                  labelText: _t('dapp_auth_request_to_label'),
                ),
              ),
              const SizedBox(height: AppTheme.contentGap),
              TextField(
                key: const Key('dappAuthAmountField'),
                controller: _authAmountController,
                decoration: InputDecoration(
                  labelText: _t('dapp_auth_request_amount_label'),
                ),
              ),
              const SizedBox(height: AppTheme.contentGap),
              TextField(
                key: const Key('dappAuthMemoField'),
                controller: _authMemoController,
                decoration: InputDecoration(
                  labelText: _t('dapp_auth_request_memo_label'),
                ),
              ),
            ],
            const SizedBox(height: AppTheme.contentGap),
            FilledButton.icon(
              key: const Key('dappAuthRequestButton'),
              onPressed: _busy ? null : _simulateAuthorizationRequest,
              icon: const Icon(Icons.gpp_good_outlined),
              label: Text(_t('dapp_auth_request')),
            ),
            const SizedBox(height: AppTheme.contentGap),
            SelectableText(
              _authorizationResult,
              key: const Key('dappAuthResultText'),
            ),
            if (_authorizationResultHistory.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppTheme.contentGap),
              for (int i = 0; i < _authorizationResultHistory.length; i++)
                _buildAuthorizationResultTile(
                  i,
                  _authorizationResultHistory[i],
                ),
            ],
          ],
        ),
        const SizedBox(height: AppTheme.sectionGap),
        XonovoSectionCard(
          key: const Key('dappCallbackCard'),
          title: _t('dapp_callback_title'),
          children: <Widget>[
            Row(
              children: <Widget>[
                TextButton(
                  key: const Key('dappCallbackDispatchButton'),
                  onPressed: (_dispatchBusy || _callbackConnector == null)
                      ? null
                      : _dispatchPendingCallbacks,
                  child: Text(
                    _dispatchBusy
                        ? _t('dapp_callback_dispatching')
                        : _t('dapp_callback_dispatch'),
                  ),
                ),
                TextButton(
                  key: const Key('dappCallbackMarkDeliveredButton'),
                  onPressed: _pendingCallbackCount == 0
                      ? null
                      : _markLatestPendingCallbackDelivered,
                  child: Text(_t('dapp_mark_delivered')),
                ),
                TextButton.icon(
                  key: const Key('dappCallbackClearButton'),
                  onPressed: _callbackEvents.isEmpty
                      ? null
                      : _clearCallbackEvents,
                  icon: const Icon(Icons.delete_outline),
                  label: Text(_t('dapp_clear_callback_log')),
                ),
              ],
            ),
            const SizedBox(height: AppTheme.contentGap),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                XonovoStatusChip(
                  key: const Key('dappCallbackPendingCountText'),
                  text:
                      '${_t('dapp_pending')}${_pendingCallbackCount.toString()}',
                  color: _pendingCallbackCount > 0
                      ? AppTheme.warningColor
                      : AppTheme.successColor,
                  icon: Icons.inbox_outlined,
                ),
                XonovoStatusChip(
                  key: const Key('dappCallbackDeadLetterCountText'),
                  text:
                      '${_t('dapp_dead_letter')}${_deadLetterCallbackCount.toString()}',
                  color: _deadLetterCallbackCount > 0
                      ? AppTheme.errorColor
                      : AppTheme.successColor,
                  icon: Icons.mail_outline,
                ),
                XonovoStatusChip(
                  key: const Key('dappCallbackAutoDispatchText'),
                  text:
                      _t('dapp_auto_dispatch') +
                          (widget._autoDispatchCallbackOutbox
                          ? _t('text_yes')
                          : _t('text_no')),
                  color: widget._autoDispatchCallbackOutbox
                      ? AppTheme.successColor
                      : AppTheme.warningColor,
                  icon: Icons.autorenew_outlined,
                ),
              ],
            ),
            const SizedBox(height: AppTheme.contentGap),
            const SizedBox(height: AppTheme.contentGap),
            Text(
              _t('dapp_connector') +
                  (_callbackConnector?.channelName ??
                      _t('dapp_connector_not_configured')),
              key: const Key('dappCallbackConnectorText'),
            ),
            const SizedBox(height: AppTheme.contentGap),
            SelectableText(
              _dispatchResult,
              key: const Key('dappCallbackDispatchResultText'),
            ),
            const SizedBox(height: AppTheme.contentGap),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const Key('dappCallbackClearOutboxButton'),
                onPressed: _pendingCallbackCount == 0
                    ? null
                    : _clearCallbackOutbox,
                child: Text(_t('dapp_clear_callback_outbox')),
              ),
            ),
            const SizedBox(height: AppTheme.contentGap),
            if (_callbackEvents.isEmpty)
              XonovoEmptyState(
                text: _t('dapp_empty_callback'),
                icon: Icons.inbox_outlined,
              )
            else
              for (int i = 0; i < _callbackEvents.length; i++)
                _buildCallbackEventTile(i),
          ],
        ),
        const SizedBox(height: AppTheme.sectionGap),
        XonovoSectionCard(
          title: _t('dapp_bridge_demo_title'),
          children: <Widget>[
            FilledButton.icon(
              key: const Key('dappOpenBridgeDemoButton'),
              onPressed: _busy ? null : _openBuiltInBridgeDemo,
              icon: const Icon(Icons.bug_report_outlined),
              label: Text(_t('dapp_btn_open_bridge_demo')),
            ),
            const SizedBox(height: AppTheme.contentGap),
            OutlinedButton.icon(
              key: const Key('dappOpenBridgeDemoAutoSmokeButton'),
              onPressed: _busy ? null : _openBuiltInBridgeDemoWithSmoke,
              icon: const Icon(Icons.play_circle_outline),
              label: Text(_t('dapp_btn_auto_smoke')),
            ),
            const SizedBox(height: AppTheme.contentGap),
              for (final (name, url) in _recommendedDapps) _buildRecommendedDappTile((name, url)),
          ],
        ),
      ],
    );
  }
}

class _AuthorizationDialogResult {
  const _AuthorizationDialogResult({
    required this.approved,
    required this.rememberScope,
  });

  final bool approved;
  final _RememberDecisionScope rememberScope;
}

enum _RememberDecisionScope { once, tenMinutes, forever }
