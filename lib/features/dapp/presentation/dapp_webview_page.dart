import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:xonovo_wallet/core/i18n/app_localizations.dart';

import '../domain/dapp_bridge_capabilities.dart';
import '../domain/dapp_bridge_error.dart';
import '../domain/dapp_bridge_event.dart';
import '../domain/dapp_webview_navigation_policy.dart';

typedef DappWebviewRequestHandler =
    Future<Map<String, dynamic>> Function(
      String pageUrl,
      Map<String, dynamic> request,
    );

typedef DappBridgeStateProvider =
    Future<Map<String, dynamic>> Function(String pageUrl);

typedef DappCrossOriginRememberedChecker =
    Future<bool> Function(String sessionOrigin, String targetHost);

typedef DappCrossOriginRememberedWriter =
    Future<void> Function(
      String sessionOrigin,
      String targetHost,
      Duration ttl,
    );

class DappWebviewPage extends StatefulWidget {
  const DappWebviewPage({
    super.key,
    required this.dappName,
    required this.initialUrl,
    required this.onWalletRequest,
    this.onBridgeStateRequested,
    this.initialHtml,
    this.bridgeContextUrl,
    this.allowedCrossOriginHosts = const <String>{},
    this.confirmWhitelistedCrossOriginNavigation = true,
    this.rememberWhitelistedCrossOriginInSession = true,
    this.rememberWhitelistedCrossOriginWithTtl = true,
    this.rememberWhitelistedCrossOriginTtl = const Duration(minutes: 10),
    this.isWhitelistedCrossOriginRemembered,
    this.onRememberWhitelistedCrossOrigin,
  });

  final String dappName;
  final String initialUrl;
  final DappWebviewRequestHandler onWalletRequest;
  final DappBridgeStateProvider? onBridgeStateRequested;
  final String? initialHtml;
  final String? bridgeContextUrl;
  final Set<String> allowedCrossOriginHosts;
  final bool confirmWhitelistedCrossOriginNavigation;
  final bool rememberWhitelistedCrossOriginInSession;
  final bool rememberWhitelistedCrossOriginWithTtl;
  final Duration rememberWhitelistedCrossOriginTtl;
  final DappCrossOriginRememberedChecker? isWhitelistedCrossOriginRemembered;
  final DappCrossOriginRememberedWriter? onRememberWhitelistedCrossOrigin;

  @override
  State<DappWebviewPage> createState() => _DappWebviewPageState();
}

class _DappWebviewPageState extends State<DappWebviewPage>
    with WidgetsBindingObserver {
  static const String _bridgeChannel = 'XONOVO_WALLET_BRIDGE';
  static const Duration _bridgeStateSyncInterval = Duration(seconds: 4);

  late final WebViewController _controller;
  bool _loading = true;
  String _currentUrl = '';
  String _bridgeStatus = '';
  Timer? _bridgeStateSyncTimer;
  bool _bridgeInjected = false;
  bool _syncInFlight = false;
  String? _lastAddress;
  String _lastCapabilitiesFingerprint = '';
  final Set<String> _sessionApprovedCrossOriginHosts = <String>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        _bridgeChannel,
        onMessageReceived: _handleBridgeMessage,
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (NavigationRequest request) async {
            final appStrings = AppStrings.of(context);
            final decision = evaluateDappWebviewNavigation(
              sessionOrigin: _resolveBridgeContextUrl(),
              targetUrl: request.url,
              allowInitialLocalDocument: widget.initialHtml != null,
              allowedCrossOriginHosts: widget.allowedCrossOriginHosts,
            );
            if (decision.decision == DappWebviewNavigationDecision.allow) {
              return NavigationDecision.navigate;
            }
            if (decision.decision ==
                DappWebviewNavigationDecision.requireUserConfirmation) {
              final sessionOrigin = _resolveBridgeContextUrl();
              final targetHost = (decision.targetHost ?? '')
                  .trim()
                  .toLowerCase();
              if (targetHost.isNotEmpty &&
                  _sessionApprovedCrossOriginHosts.contains(targetHost)) {
                if (mounted) {
                  setState(() {
                    _bridgeStatus = appStrings.tf(
                      'dapp_webview_status_allowed_session',
                      {'host': targetHost},
                    );
                  });
                }
                return NavigationDecision.navigate;
              }
              final checker = widget.isWhitelistedCrossOriginRemembered;
              if (widget.rememberWhitelistedCrossOriginWithTtl &&
                  checker != null &&
                  targetHost.isNotEmpty) {
                try {
                  final remembered = await checker(sessionOrigin, targetHost);
                  if (remembered) {
                    _sessionApprovedCrossOriginHosts.add(targetHost);
                    if (mounted) {
                      setState(() {
                        _bridgeStatus = appStrings.tf(
                          'dapp_webview_status_allowed_memory',
                          {'host': targetHost},
                        );
                      });
                    }
                    return NavigationDecision.navigate;
                  }
                } catch (_) {
                  // Ignore checker failures and continue with interactive confirm.
                }
              }
              if (!widget.confirmWhitelistedCrossOriginNavigation) {
                if (mounted) {
                  setState(() {
                    _bridgeStatus = appStrings.tf(
                      'dapp_webview_status_allowed_whitelist',
                      {'host': decision.targetHost ?? ''},
                    );
                  });
                }
                return NavigationDecision.navigate;
              }
              final confirmResult =
                  await _confirmWhitelistedCrossOriginNavigation(
                    targetUrl: request.url,
                    targetHost: decision.targetHost ?? '',
                  );
              if (confirmResult.approved) {
                if (widget.rememberWhitelistedCrossOriginInSession &&
                    confirmResult.rememberInSession &&
                    targetHost.isNotEmpty) {
                  _sessionApprovedCrossOriginHosts.add(targetHost);
                }
                if (widget.rememberWhitelistedCrossOriginWithTtl &&
                    confirmResult.rememberWithTtl &&
                    widget.onRememberWhitelistedCrossOrigin != null &&
                    targetHost.isNotEmpty &&
                    widget.rememberWhitelistedCrossOriginTtl > Duration.zero) {
                  try {
                    await widget.onRememberWhitelistedCrossOrigin!(
                      sessionOrigin,
                      targetHost,
                      widget.rememberWhitelistedCrossOriginTtl,
                    );
                    _sessionApprovedCrossOriginHosts.add(targetHost);
                  } catch (_) {
                    // Ignore persistence failures after user explicitly approved.
                  }
                }
                if (mounted) {
                  setState(() {
                    final rememberedWithTtl =
                        widget.rememberWhitelistedCrossOriginWithTtl &&
                        confirmResult.rememberWithTtl &&
                        targetHost.isNotEmpty;
                    _bridgeStatus = rememberedWithTtl
                        ? appStrings.tf(
                            'dapp_webview_status_confirmed_with_ttl',
                            {'host': targetHost},
                          )
                        : widget.rememberWhitelistedCrossOriginInSession &&
                              confirmResult.rememberInSession &&
                              targetHost.isNotEmpty
                        ? appStrings.tf(
                            'dapp_webview_status_confirmed_with_session',
                            {'host': targetHost},
                          )
                        : appStrings.tf('dapp_webview_status_confirmed', {
                            'host': decision.targetHost ?? '',
                          });
                  });
                }
                return NavigationDecision.navigate;
              }
              if (mounted) {
                setState(() {
                  _bridgeStatus = appStrings.tf(
                    'dapp_webview_status_cancelled',
                    {'host': decision.targetHost ?? ''},
                  );
                });
              }
              return NavigationDecision.prevent;
            }
            if (mounted) {
              setState(() {
                _bridgeStatus = appStrings.tf('dapp_webview_status_blocked', {
                  'reason': decision.reason,
                });
              });
            }
            return NavigationDecision.prevent;
          },
          onPageStarted: (String url) {
            if (!mounted) {
              return;
            }
            setState(() {
              _loading = true;
              _currentUrl = url;
              _bridgeInjected = false;
            });
            _resetBridgeStateCache();
          },
          onPageFinished: (String url) async {
            if (!mounted) {
              return;
            }
            setState(() {
              _loading = false;
              _currentUrl = url;
            });
            await _injectBridgeScript();
          },
          onWebResourceError: (WebResourceError error) {
            if (!mounted) {
              return;
            }
            setState(() {
              _bridgeStatus = _t('dapp_webview_status_load_error', {
                'error': error.description,
              });
            });
          },
        ),
      );
    final initialHtml = widget.initialHtml;
    if (initialHtml != null) {
      _currentUrl = _resolveBridgeContextUrl();
      unawaited(_controller.loadHtmlString(initialHtml));
    } else {
      unawaited(_controller.loadRequest(Uri.parse(widget.initialUrl)));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _bridgeStateSyncTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bridgeStatus = AppStrings.of(context).t('dapp_webview_status_ready');
  }

  String _t(String key, [Map<String, String> params = const {}]) {
    return AppStrings.of(context).tf(key, params);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      return;
    }
    unawaited(_syncBridgeState());
  }

  Future<void> _injectBridgeScript() async {
    const script = '''
(() => {
  if (window.xonovoWallet) {
    return;
  }
  const pending = {};
  const listeners = {};
  let seq = 0;
  function send(method, params) {
    return new Promise((resolve, reject) => {
      const id = 'xonovo_' + Date.now() + '_' + (++seq);
      pending[id] = { resolve, reject };
      XONOVO_WALLET_BRIDGE.postMessage(JSON.stringify({
        id,
        method,
        params: params || {}
      }));
    });
  }
  function on(eventName, handler) {
    if (!eventName || typeof handler !== 'function') {
      return () => {};
    }
    if (!listeners[eventName]) {
      listeners[eventName] = [];
    }
    listeners[eventName].push(handler);
    return () => off(eventName, handler);
  }
  function off(eventName, handler) {
    if (!eventName || !listeners[eventName]) {
      return;
    }
    listeners[eventName] = listeners[eventName].filter((item) => item !== handler);
  }
  function emit(eventName, data) {
    const handlers = listeners[eventName] || [];
    handlers.forEach((handler) => {
      try {
        handler(data || {});
      } catch (_) {}
    });
  }
  window.xonovoWallet = {
    request(method, params) {
      return send(method, params);
    },
    connect(params) {
      return send('connect', params);
    },
    getCapabilities(params) {
      return send('get_capabilities', params);
    },
    capabilities(params) {
      return send('get_capabilities', params);
    },
    signMessage(params) {
      return send('sign_message', params);
    },
    sendTransaction(params) {
      return send('send_transaction', params);
    },
    on(eventName, handler) {
      return on(eventName, handler);
    },
    off(eventName, handler) {
      off(eventName, handler);
    },
  };
  window.addEventListener('xonovo_wallet_response', (event) => {
    const detail = event && event.detail ? event.detail : {};
    const id = detail.id;
    if (!id || !pending[id]) {
      return;
    }
    const target = pending[id];
    delete pending[id];
    if (detail.ok === true) {
      target.resolve(detail.result || {});
      return;
    }
    target.reject(detail.error || { message: 'Wallet request rejected' });
  });
  window.addEventListener('xonovo_wallet_event', (event) => {
    const detail = event && event.detail ? event.detail : {};
    const eventName = detail.event;
    if (!eventName) {
      return;
    }
    emit(eventName, detail.data || {});
  });
})();
''';
    try {
      await _controller.runJavaScript(script);
      await _emitBridgeEvent(
        buildWalletReadyBridgeEvent(
          currentUrl: _resolveBridgeContextUrl(),
          bridgeVersion: DappBridgeCapabilities.bridgeVersion,
        ),
      );
      _bridgeInjected = true;
      _ensureBridgeStateSyncTimer();
      unawaited(_syncBridgeState());
      if (!mounted) {
        return;
      }
      setState(() {
        _bridgeStatus = _t('dapp_webview_status_injected');
      });
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _bridgeStatus = _t('dapp_webview_status_inject_failed', {
          'error': e.toString(),
        });
      });
    }
  }

  void _resetBridgeStateCache() {
    _lastAddress = null;
    _lastCapabilitiesFingerprint = '';
  }

  void _ensureBridgeStateSyncTimer() {
    if (widget.onBridgeStateRequested == null) {
      _bridgeStateSyncTimer?.cancel();
      _bridgeStateSyncTimer = null;
      return;
    }
    _bridgeStateSyncTimer?.cancel();
    _bridgeStateSyncTimer = Timer.periodic(_bridgeStateSyncInterval, (_) {
      unawaited(_syncBridgeState());
    });
  }

  Future<void> _syncBridgeState() async {
    final provider = widget.onBridgeStateRequested;
    if (provider == null || _syncInFlight || !_bridgeInjected) {
      return;
    }
    _syncInFlight = true;
    try {
      final state = await provider(_resolveBridgeContextUrl());
      final addressText = (state['address'] ?? '').toString().trim();
      final address = addressText.isEmpty ? null : addressText;
      final capabilitiesRaw = state['capabilities'];
      final capabilities = capabilitiesRaw is Map
          ? Map<String, dynamic>.from(capabilitiesRaw)
          : null;
      final capabilitiesFingerprint = buildCapabilitiesFingerprint(
        capabilities,
      );
      final events = deriveBridgeEventsFromSnapshotChange(
        previousAddress: _lastAddress,
        nextAddress: address,
        previousCapabilitiesFingerprint: _lastCapabilitiesFingerprint,
        nextCapabilitiesFingerprint: capabilitiesFingerprint,
        nextCapabilities: capabilities,
      );
      _lastAddress = address;
      _lastCapabilitiesFingerprint = capabilitiesFingerprint;
      for (final event in events) {
        await _emitBridgeEvent(event);
      }
    } catch (_) {
      // Keep polling; transient failures should not interrupt the bridge.
    } finally {
      _syncInFlight = false;
    }
  }

  Future<({bool approved, bool rememberInSession, bool rememberWithTtl})>
  _confirmWhitelistedCrossOriginNavigation({
    required String targetUrl,
    required String targetHost,
  }) async {
    if (!mounted) {
      return (
        approved: false,
        rememberInSession: false,
        rememberWithTtl: false,
      );
    }
    final result =
        await showDialog<
          ({bool approved, bool rememberInSession, bool rememberWithTtl})
        >(
          context: context,
          builder: (BuildContext context) {
            var rememberInSession = false;
            var rememberWithTtl = false;
            return StatefulBuilder(
              builder: (BuildContext context, StateSetter setDialogState) {
                return AlertDialog(
                  title: Text(_t('dapp_webview_confirm_cross_origin_title')),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        _t('dapp_webview_confirm_cross_origin_body', {
                          'targetHost': targetHost.isEmpty ? '-' : targetHost,
                          'targetUrl': targetUrl,
                        }),
                      ),
                      if (widget
                          .rememberWhitelistedCrossOriginInSession) ...<Widget>[
                        const SizedBox(height: 10),
                        CheckboxListTile(
                          value: rememberInSession,
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text(
                            _t('dapp_webview_checkbox_remember_session'),
                          ),
                          onChanged: (bool? value) {
                            setDialogState(() {
                              rememberInSession = value == true;
                            });
                          },
                        ),
                      ],
                      if (widget.rememberWhitelistedCrossOriginWithTtl &&
                          widget.onRememberWhitelistedCrossOrigin != null &&
                          widget.rememberWhitelistedCrossOriginTtl >
                              Duration.zero) ...<Widget>[
                        CheckboxListTile(
                          value: rememberWithTtl,
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text(
                            _t('dapp_webview_checkbox_remember_ttl', {
                              'duration': _buildTtlRememberLabel(
                                widget.rememberWhitelistedCrossOriginTtl,
                              ),
                            }),
                          ),
                          onChanged: (bool? value) {
                            setDialogState(() {
                              rememberWithTtl = value == true;
                            });
                          },
                        ),
                      ],
                    ],
                  ),
                  actions: <Widget>[
                    TextButton(
                      onPressed: () => Navigator.of(context).pop((
                        approved: false,
                        rememberInSession: false,
                        rememberWithTtl: false,
                      )),
                      child: Text(_t('btn_cancel')),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.of(context).pop((
                        approved: true,
                        rememberInSession:
                            widget.rememberWhitelistedCrossOriginInSession
                            ? rememberInSession
                            : false,
                        rememberWithTtl:
                            widget.rememberWhitelistedCrossOriginWithTtl &&
                                widget.onRememberWhitelistedCrossOrigin !=
                                    null &&
                                widget.rememberWhitelistedCrossOriginTtl >
                                    Duration.zero
                            ? rememberWithTtl
                            : false,
                      )),
                      child: Text(_t('btn_ok')),
                    ),
                  ],
                );
              },
            );
          },
        );
    return result ??
        (approved: false, rememberInSession: false, rememberWithTtl: false);
  }

  String _buildTtlRememberLabel(Duration ttl) {
    final minutes = ttl.inMinutes;
    if (minutes > 0) {
      return _t('dapp_webview_duration_minutes', {
        'minutes': minutes.toString(),
      });
    }
    final seconds = ttl.inSeconds;
    if (seconds > 0) {
      return _t('dapp_webview_duration_seconds', {
        'seconds': seconds.toString(),
      });
    }
    return _t('dapp_webview_duration_short');
  }

  String _resolveBridgeContextUrl() {
    final custom = (widget.bridgeContextUrl ?? '').trim();
    if (custom.isNotEmpty) {
      return custom;
    }
    if (_currentUrl.trim().isNotEmpty) {
      return _currentUrl;
    }
    return widget.initialUrl;
  }

  String _resolveDisplayUrl() {
    if (widget.initialHtml != null) {
      return _resolveBridgeContextUrl();
    }
    if (_currentUrl.trim().isNotEmpty) {
      return _currentUrl;
    }
    return widget.initialUrl;
  }

  Future<void> _handleBridgeMessage(JavaScriptMessage message) async {
    final raw = message.message.trim();
    Map<String, dynamic> request = const <String, dynamic>{};
    String requestId = 'unknown';
    final appStrings = AppStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        throw const FormatException('bridge payload must be JSON object');
      }
      request = Map<String, dynamic>.from(decoded);
      requestId = (request['id'] ?? 'unknown').toString();
    } catch (e) {
      await _emitBridgeResponse(
        id: requestId,
        ok: false,
        error: <String, dynamic>{
          'code': DappBridgeErrorCode.bridgeInvalidPayload,
          'message': 'invalid bridge payload: $e',
        },
      );
      return;
    }

    final method = (request['method'] ?? '-').toString();
    if (!mounted) {
      return;
    }
    setState(() {
      _bridgeStatus = _t('dapp_webview_status_request_received', {
        'method': method,
        'requestId': requestId,
      });
    });

    try {
      final response = await widget.onWalletRequest(
        _resolveBridgeContextUrl(),
        request,
      );
      final ok = response['ok'] == true;
      if (ok) {
        await _emitBridgeResponse(
          id: requestId,
          ok: true,
          result: response['result'],
        );
        final events = deriveBridgeEventsFromSuccess(
          method: method,
          result: response['result'],
        );
        for (final event in events) {
          await _emitBridgeEvent(event);
        }
        if (!mounted) {
          return;
        }
        setState(() {
          _bridgeStatus = _t('dapp_webview_status_request_success', {
            'requestId': requestId,
          });
        });
      } else {
        final errorPayload = response['error'];
        final normalizedError = _normalizeErrorPayload(errorPayload);
        final code = (normalizedError['code'] ?? '').toString();
        final message = (normalizedError['message'] ?? '').toString();
        final uiHint = resolveDappBridgeErrorUiHint(
          code,
          appStrings: appStrings,
        );
        await _emitBridgeResponse(
          id: requestId,
          ok: false,
          error: normalizedError,
        );
        if (!mounted) {
          return;
        }
        setState(() {
          _bridgeStatus = _t('dapp_webview_status_request_failed', {
            'message': '${uiHint.title} [$code] ($requestId)',
          });
        });
        await _emitBridgeEvent(
          DappBridgeEvent(
            name: DappBridgeEventName.walletError,
            payload: <String, dynamic>{
              'requestId': requestId,
              'code': code,
              'message': message,
            },
          ),
        );
        if (!mounted) {
          return;
        }
        if (uiHint.handling == DappBridgeUiHandling.notify) {
          messenger.showSnackBar(
            SnackBar(content: Text('${uiHint.title}: $message')),
          );
        }
      }
    } catch (e) {
      await _emitBridgeResponse(
        id: requestId,
        ok: false,
        error: <String, dynamic>{
          'code': DappBridgeErrorCode.bridgeHandlerException,
          'message': e.toString(),
        },
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _bridgeStatus = _t('dapp_webview_status_process_failed', {
          'requestId': requestId,
        });
      });
      await _emitBridgeEvent(
        DappBridgeEvent(
          name: DappBridgeEventName.walletError,
          payload: <String, dynamic>{
            'requestId': requestId,
            'code': DappBridgeErrorCode.bridgeHandlerException,
            'message': e.toString(),
          },
        ),
      );
    }
  }

  Future<void> _emitBridgeResponse({
    required String id,
    required bool ok,
    dynamic result,
    Map<String, dynamic>? error,
  }) async {
    final payload = <String, dynamic>{
      'id': id,
      'ok': ok,
      if (result != null) 'result': result,
      if (error != null) 'error': error,
    };
    final payloadJson = jsonEncode(payload);
    final payloadLiteral = jsonEncode(payloadJson);
    final script =
        'window.dispatchEvent(new CustomEvent("xonovo_wallet_response", { detail: JSON.parse($payloadLiteral) }));';
    await _controller.runJavaScript(script);
  }

  Future<void> _emitBridgeEvent(DappBridgeEvent event) async {
    final payload = <String, dynamic>{
      'event': event.name,
      'data': event.payload,
    };
    final payloadJson = jsonEncode(payload);
    final payloadLiteral = jsonEncode(payloadJson);
    final script =
        'window.dispatchEvent(new CustomEvent("xonovo_wallet_event", { detail: JSON.parse($payloadLiteral) }));';
    await _controller.runJavaScript(script);
  }

  Map<String, dynamic> _normalizeErrorPayload(dynamic errorPayload) {
    if (errorPayload is Map) {
      final map = Map<String, dynamic>.from(errorPayload);
      final code = (map['code'] ?? '').toString().trim();
      if (code.isEmpty) {
        map['code'] = DappBridgeErrorCode.unknownError;
      }
      final message = (map['message'] ?? '').toString().trim();
      if (message.isEmpty) {
        map['message'] = 'Unknown wallet error';
      }
      return map;
    }
    final text = (errorPayload ?? '').toString().trim();
    return <String, dynamic>{
      'code': DappBridgeErrorCode.unknownError,
      'message': text.isEmpty ? 'Unknown wallet error' : text,
    };
  }

  @override
  Widget build(BuildContext context) {
    final appStrings = AppStrings.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.dappName),
        actions: <Widget>[
          IconButton(
            tooltip: appStrings.t('btn_reload_sdk'),
            onPressed: () => _controller.reload(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            color: Colors.blueGrey.shade50,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  _resolveDisplayUrl(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  _bridgeStatus,
                  style: Theme.of(context).textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Expanded(child: WebViewWidget(controller: _controller)),
        ],
      ),
    );
  }
}
