import 'package:flutter_test/flutter_test.dart';
import 'package:xonovo_wallet/features/dapp/domain/dapp_webview_navigation_policy.dart';

void main() {
  test('allows same-origin http navigation', () {
    final result = evaluateDappWebviewNavigation(
      sessionOrigin: 'https://app.example.com',
      targetUrl: 'https://app.example.com/swap',
      allowInitialLocalDocument: false,
    );
    expect(result.decision, DappWebviewNavigationDecision.allow);
    expect(result.reason, 'same_origin_allowed');
  });

  test('blocks cross-origin navigation', () {
    final result = evaluateDappWebviewNavigation(
      sessionOrigin: 'https://app.example.com',
      targetUrl: 'https://evil.example.net/phishing',
      allowInitialLocalDocument: false,
    );
    expect(result.decision, DappWebviewNavigationDecision.block);
    expect(result.reason, 'cross_origin_blocked');
  });

  test('whitelisted cross-origin requires user confirmation', () {
    final result = evaluateDappWebviewNavigation(
      sessionOrigin: 'https://app.example.com',
      targetUrl: 'https://docs.novovm.org/guide',
      allowInitialLocalDocument: false,
      allowedCrossOriginHosts: const <String>{'novovm.org'},
    );
    expect(
      result.decision,
      DappWebviewNavigationDecision.requireUserConfirmation,
    );
    expect(result.reason, 'cross_origin_whitelisted_requires_confirmation');
    expect(result.targetHost, 'docs.novovm.org');
    expect(result.targetOrigin, 'https://docs.novovm.org');
  });

  test('blocks unsupported scheme', () {
    final result = evaluateDappWebviewNavigation(
      sessionOrigin: 'https://app.example.com',
      targetUrl: 'javascript:alert(1)',
      allowInitialLocalDocument: false,
    );
    expect(result.decision, DappWebviewNavigationDecision.block);
    expect(result.reason, 'unsupported_scheme_or_invalid_url');
  });

  test('allows local document urls for built-in html mode', () {
    final result = evaluateDappWebviewNavigation(
      sessionOrigin: 'https://demo.xonovo.wallet',
      targetUrl: 'about:blank',
      allowInitialLocalDocument: true,
    );
    expect(result.decision, DappWebviewNavigationDecision.allow);
    expect(result.reason, 'local_document_allowed');
  });
}
