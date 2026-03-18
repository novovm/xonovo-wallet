import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novovm_wallet_sdk/novovm_wallet_sdk.dart';
import 'package:xonovo_wallet/core/i18n/app_localizations.dart';
import 'package:xonovo_wallet/core/security/local_wallet_account_vault.dart';
import 'package:xonovo_wallet/core/security/signer_strategy.dart';
import 'package:xonovo_wallet/features/dapp/data/in_memory_dapp_callback_bridge.dart';
import 'package:xonovo_wallet/features/dapp/data/in_memory_dapp_callback_connector.dart';
import 'package:xonovo_wallet/features/dapp/data/local_dapp_navigation_policy_vault.dart';
import 'package:xonovo_wallet/features/dapp/domain/dapp_authorization.dart';
import 'package:xonovo_wallet/features/dapp/domain/dapp_authorization_outcome.dart';
import 'package:xonovo_wallet/features/dapp/presentation/dapp_hub_page.dart';

Future<void> _tapConnectButton(WidgetTester tester) async {
  final button = find.byKey(const Key('dappConnectButton'));
  await tester.scrollUntilVisible(
    button,
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

Future<void> _fillConnectForm(
  WidgetTester tester, {
  required String name,
  required String url,
}) async {
  final nameField = find.byKey(const Key('dappConnectNameField'));
  final urlField = find.byKey(const Key('dappConnectUrlField'));
  await tester.scrollUntilVisible(
    nameField,
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  await tester.enterText(nameField, name);
  await tester.enterText(urlField, url);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final zh = AppStrings(const Locale('zh', 'CN'));

  setUp(() {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
  });

  testWidgets('connect and disconnect dapp session', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          useMaterial3: true,
          splashFactory: NoSplash.splashFactory,
        ),
        home: Scaffold(body: DappHubPage()),
      ),
    );
    await tester.pumpAndSettle();

    await _fillConnectForm(
      tester,
      name: 'My DApp',
      url: 'https://app.example.com/swap',
    );

    await _tapConnectButton(tester);

    expect(
      find.byKey(const ValueKey<String>('dappSession_https://app.example.com')),
      findsOneWidget,
    );
    expect(
      find.byKey(
        const ValueKey<String>('dappOpenWebview_https://app.example.com'),
      ),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(
        const ValueKey<String>('dappDisconnect_https://app.example.com'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('My DApp'), findsNothing);
    expect(find.text(zh.t('dapp_no_session')), findsOneWidget);
  });

  testWidgets('shows built-in bridge demo entry buttons', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          useMaterial3: true,
          splashFactory: NoSplash.splashFactory,
        ),
        home: Scaffold(body: DappHubPage()),
      ),
    );
    await tester.pumpAndSettle();

    final demoButton = find.byKey(const Key('dappOpenBridgeDemoButton'));
    await tester.scrollUntilVisible(
      demoButton,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(demoButton, findsOneWidget);
    expect(
      find.byKey(const Key('dappOpenBridgeDemoAutoSmokeButton')),
      findsOneWidget,
    );
  });

  testWidgets(
    'clear cross-origin remembered approvals button clears ttl memory',
    (WidgetTester tester) async {
      final navigationVault = LocalDappNavigationPolicyVault(
        storage: const FlutterSecureStorage(),
      );
      await navigationVault.rememberCrossOriginApproval(
        sessionOrigin: 'https://demo.xonovo.wallet',
        targetHost: 'docs.novovm.org',
        ttl: const Duration(minutes: 10),
      );
      expect(
        await navigationVault.hasRememberedCrossOriginApproval(
          sessionOrigin: 'https://demo.xonovo.wallet',
          targetHost: 'docs.novovm.org',
        ),
        isTrue,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            useMaterial3: true,
            splashFactory: NoSplash.splashFactory,
          ),

          home: Scaffold(
            body: DappHubPage(navigationPolicyVault: navigationVault),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final clearRememberButton = find.byKey(
        const Key('dappNavWhitelistClearRememberButton'),
      );
      expect(clearRememberButton, findsOneWidget);
      await tester.scrollUntilVisible(
        clearRememberButton,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(clearRememberButton);
      await tester.pumpAndSettle();

      expect(
        await navigationVault.hasRememberedCrossOriginApproval(
          sessionOrigin: 'https://demo.xonovo.wallet',
          targetHost: 'docs.novovm.org',
        ),
        isFalse,
      );
    },
  );

  testWidgets('shows remembered approvals and supports deleting single item', (
    WidgetTester tester,
  ) async {
    final navigationVault = LocalDappNavigationPolicyVault(
      storage: const FlutterSecureStorage(),
    );
    await navigationVault.rememberCrossOriginApproval(
      sessionOrigin: 'https://demo.xonovo.wallet',
      targetHost: 'docs.novovm.org',
      ttl: const Duration(minutes: 10),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          useMaterial3: true,
          splashFactory: NoSplash.splashFactory,
        ),

        home: Scaffold(
          body: DappHubPage(navigationPolicyVault: navigationVault),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining(zh.tf('dapp_nav_remember_count', {'count': '1'})),
      findsOneWidget,
    );
    expect(find.text('docs.novovm.org'), findsOneWidget);
    final deleteButton = find.byKey(
      const ValueKey<String>(
        'dappNavRememberDelete_https://demo.xonovo.wallet|docs.novovm.org',
      ),
    );
    expect(deleteButton, findsOneWidget);
    await tester.tap(deleteButton);
    await tester.pumpAndSettle();

    expect(
      find.textContaining(zh.tf('dapp_nav_remember_count', {'count': '0'})),
      findsOneWidget,
    );
    expect(find.byKey(const Key('dappNavRememberEmptyText')), findsOneWidget);
    expect(
      await navigationVault.hasRememberedCrossOriginApproval(
        sessionOrigin: 'https://demo.xonovo.wallet',
        targetHost: 'docs.novovm.org',
      ),
      isFalse,
    );
  });

  testWidgets('supports clearing remembered approvals by origin group', (
    WidgetTester tester,
  ) async {
    final navigationVault = LocalDappNavigationPolicyVault(
      storage: const FlutterSecureStorage(),
    );
    await navigationVault.rememberCrossOriginApproval(
      sessionOrigin: 'https://demo.xonovo.wallet',
      targetHost: 'docs.novovm.org',
      ttl: const Duration(minutes: 10),
    );
    await navigationVault.rememberCrossOriginApproval(
      sessionOrigin: 'https://demo.xonovo.wallet',
      targetHost: 'bridge.novovm.org',
      ttl: const Duration(minutes: 10),
    );
    await navigationVault.rememberCrossOriginApproval(
      sessionOrigin: 'https://swap.novovm.org',
      targetHost: 'docs.novovm.org',
      ttl: const Duration(minutes: 10),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          useMaterial3: true,
          splashFactory: NoSplash.splashFactory,
        ),

        home: Scaffold(
          body: DappHubPage(navigationPolicyVault: navigationVault),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining(zh.tf('dapp_nav_remember_count', {'count': '3'})),
      findsOneWidget,
    );
    expect(
      find.textContaining(
        zh.tf('dapp_nav_remember_group_count', {'count': '2'}),
      ),
      findsOneWidget,
    );
    final clearOriginButton = find.byKey(
      const ValueKey<String>(
        'dappNavRememberClearOrigin_https://demo.xonovo.wallet',
      ),
    );
    expect(clearOriginButton, findsOneWidget);
    await tester.tap(clearOriginButton);
    await tester.pumpAndSettle();

    expect(
      find.textContaining(zh.tf('dapp_nav_remember_count', {'count': '1'})),
      findsOneWidget,
    );
    expect(
      find.textContaining(
        zh.tf('dapp_nav_remember_group_count', {'count': '1'}),
      ),
      findsOneWidget,
    );
    expect(
      await navigationVault.hasRememberedCrossOriginApproval(
        sessionOrigin: 'https://demo.xonovo.wallet',
        targetHost: 'docs.novovm.org',
      ),
      isFalse,
    );
    expect(
      await navigationVault.hasRememberedCrossOriginApproval(
        sessionOrigin: 'https://swap.novovm.org',
        targetHost: 'docs.novovm.org',
      ),
      isTrue,
    );
  });

  testWidgets(
    'remembered approvals auto-expire from list by periodic refresh',
    (WidgetTester tester) async {
      var now = DateTime.utc(2026, 3, 18, 0, 0, 0);
      final navigationVault = LocalDappNavigationPolicyVault(
        storage: const FlutterSecureStorage(),
        nowProvider: () => now,
      );
      await navigationVault.rememberCrossOriginApproval(
        sessionOrigin: 'https://demo.xonovo.wallet',
        targetHost: 'docs.novovm.org',
        ttl: const Duration(seconds: 40),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            useMaterial3: true,
            splashFactory: NoSplash.splashFactory,
          ),

          home: Scaffold(
            body: DappHubPage(navigationPolicyVault: navigationVault),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining(zh.tf('dapp_nav_remember_count', {'count': '1'})),
        findsOneWidget,
      );

      now = now.add(const Duration(seconds: 50));
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();

      expect(
        find.textContaining(zh.tf('dapp_nav_remember_count', {'count': '0'})),
        findsOneWidget,
      );
      expect(find.byKey(const Key('dappNavRememberEmptyText')), findsOneWidget);
    },
  );

  testWidgets('callback bridge event is shown in callback log card', (
    WidgetTester tester,
  ) async {
    final bridge = InMemoryDappCallbackBridge();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          useMaterial3: true,
          splashFactory: NoSplash.splashFactory,
        ),

        home: Scaffold(body: DappHubPage(callbackBridge: bridge)),
      ),
    );
    await tester.pumpAndSettle();

    bridge.dispatchAuthorizationOutcome(
      DappAuthorizationOutcome(
        timeIso8601: DateTime.now().toUtc().toIso8601String(),
        request: const DappAuthorizationRequest(
          origin: 'https://bridge.example.com',
          type: DappAuthorizationType.signMessage,
          message: 'bridge callback',
        ),
        dapp: 'Bridge DApp',
        approved: true,
        policyApplied: false,
        execution: <String, dynamic>{'status': 'signed'},
      ),
    );
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pumpAndSettle();

    final callbackCard = find.byKey(const Key('dappCallbackCard'));
    expect(callbackCard, findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('dappCallbackEvent_0')),
      findsOneWidget,
    );
    expect(find.textContaining('authorization_resolved'), findsWidgets);
    expect(find.textContaining('sign_message / 已同意'), findsWidgets);
    expect(find.textContaining('https://bridge.example.com'), findsWidgets);

    final clearButton = find.byKey(const Key('dappCallbackClearButton'));
    await tester.ensureVisible(clearButton);
    await tester.pumpAndSettle();
    await tester.tap(clearButton);
    await tester.pumpAndSettle();
    expect(find.text(zh.t('dapp_empty_callback')), findsOneWidget);

    bridge.dispose();
  });

  testWidgets('dispatch button delivers pending callbacks via connector', (
    WidgetTester tester,
  ) async {
    final connector = InMemoryDappCallbackConnector(
      channelName: 'test_connector',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          useMaterial3: true,
          splashFactory: NoSplash.splashFactory,
        ),

        home: Scaffold(body: DappHubPage(callbackConnector: connector)),
      ),
    );
    await tester.pumpAndSettle();

    await _fillConnectForm(
      tester,
      name: 'Dispatch DApp',
      url: 'https://dispatch.example.com',
    );
    await _tapConnectButton(tester);

    final authButton = find.byKey(const Key('dappAuthRequestButton'));
    if (find.byType(Scrollable).evaluate().isNotEmpty) {
      await tester.scrollUntilVisible(
        authButton,
        300,
        scrollable: find.byType(Scrollable).first,
      );
    } else {
      await tester.ensureVisible(authButton);
    }
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('dappAuthOriginField')),
      'https://dispatch.example.com',
    );
    await tester.enterText(
      find.byKey(const Key('dappAuthMessageField')),
      'dispatch callback event',
    );
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.tap(authButton);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '同意'));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pumpAndSettle();

    expect(find.textContaining('${zh.t('dapp_pending')}1'), findsOneWidget);
    expect(
      find.textContaining('${zh.t('dapp_connector')}test_connector'),
      findsOneWidget,
    );
    final dispatchButton = find.byKey(const Key('dappCallbackDispatchButton'));
    await tester.ensureVisible(dispatchButton);
    await tester.pumpAndSettle();
    await tester.tap(dispatchButton);
    await tester.pumpAndSettle();

    expect(find.textContaining('${zh.t('dapp_pending')}0'), findsOneWidget);
    expect(find.textContaining('${zh.t('dapp_dead_letter')}0'), findsOneWidget);
    expect(connector.deliveredEvents.length, 1);
    final dispatchResult = tester.widget<SelectableText>(
      find.byKey(const Key('dappCallbackDispatchResultText')),
    );
    expect(dispatchResult.data, contains('"connector": "test_connector"'));
    expect(dispatchResult.data, contains('"delivered": 1'));
  });

  testWidgets('auto dispatch delivers callback outbox when enabled', (
    WidgetTester tester,
  ) async {
    final connector = InMemoryDappCallbackConnector(
      channelName: 'auto_connector',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          useMaterial3: true,
          splashFactory: NoSplash.splashFactory,
        ),

        home: Scaffold(
          body: DappHubPage(
            callbackConnector: connector,
            autoDispatchCallbackOutbox: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _fillConnectForm(
      tester,
      name: 'Auto Dispatch DApp',
      url: 'https://auto-dispatch.example.com',
    );
    await _tapConnectButton(tester);

    final authButton = find.byKey(const Key('dappAuthRequestButton'));
    await tester.scrollUntilVisible(
      authButton,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('dappAuthOriginField')),
      'https://auto-dispatch.example.com',
    );
    await tester.enterText(
      find.byKey(const Key('dappAuthMessageField')),
      'auto dispatch callback event',
    );
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.tap(authButton);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '同意'));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('${zh.t('dapp_auto_dispatch')}${zh.t('text_yes')}'),
      findsOneWidget,
    );
    expect(find.textContaining('${zh.t('dapp_pending')}0'), findsOneWidget);
    expect(connector.deliveredEvents.length, 1);
    final dispatchResult = tester.widget<SelectableText>(
      find.byKey(const Key('dappCallbackDispatchResultText')),
    );
    expect(
      dispatchResult.data,
      contains('"trigger": "authorization_auto_dispatch"'),
    );
    expect(dispatchResult.data, contains('"delivered": 1'));
  });

  testWidgets('authorization request shows risk dialog and can approve', (
    WidgetTester tester,
  ) async {
    Map<String, dynamic>? callbackPayload;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          useMaterial3: true,
          splashFactory: NoSplash.splashFactory,
        ),

        home: Scaffold(
          body: DappHubPage(
            onAuthorizationResolved: (outcome) {
              callbackPayload = outcome.toJson();
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _fillConnectForm(
      tester,
      name: 'Auth DApp',
      url: 'https://auth.example.com',
    );
    await _tapConnectButton(tester);

    final authButton = find.byKey(const Key('dappAuthRequestButton'));
    await tester.scrollUntilVisible(
      authButton,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(authButton);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('dappAuthOriginField')),
      'https://auth.example.com/path',
    );
    await tester.enterText(
      find.byKey(const Key('dappAuthMessageField')),
      'approve all operations for testing',
    );
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.ensureVisible(authButton);
    await tester.pumpAndSettle();
    await tester.tap(authButton);
    await tester.pumpAndSettle();

    expect(find.text(zh.t('dapp_auth_title')), findsOneWidget);
    expect(find.textContaining(zh.t('dapp_auth_risk')), findsOneWidget);
    expect(find.textContaining(zh.t('dapp_hint_auth_keyword')), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, '同意'));
    await tester.pumpAndSettle();

    final result = tester.widget<SelectableText>(
      find.byKey(const Key('dappAuthResultText')),
    );
    expect(result.data, contains('已同意'));
    expect(result.data, contains('sign_message'));
    expect(result.data, contains('"status": "signed"'));
    expect(callbackPayload, isNotNull);
    expect(callbackPayload!['decision'], '已同意');
    expect(callbackPayload!['requestType'], 'sign_message');
    expect(callbackPayload!['origin'], 'https://auth.example.com');
    expect(callbackPayload!['policyApplied'], isFalse);
    final execution = callbackPayload!['execution'] as Map<String, dynamic>;
    expect(execution['status'], 'signed');

    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('dappCallbackPendingCountText')),
      findsOneWidget,
    );
    expect(find.textContaining('${zh.t('dapp_pending')}1'), findsOneWidget);
    expect(find.textContaining('${zh.t('dapp_dead_letter')}0'), findsOneWidget);
    final markButton = find.byKey(const Key('dappCallbackMarkDeliveredButton'));
    await tester.ensureVisible(markButton);
    await tester.pumpAndSettle();
    await tester.tap(markButton);
    await tester.pumpAndSettle();
    expect(find.textContaining('${zh.t('dapp_pending')}0'), findsOneWidget);
  });

  testWidgets('authorization request validates origin and session', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          useMaterial3: true,
          splashFactory: NoSplash.splashFactory,
        ),
        home: Scaffold(body: DappHubPage()),
      ),
    );
    await tester.pumpAndSettle();

    final authButton = find.byKey(const Key('dappAuthRequestButton'));
    await tester.scrollUntilVisible(
      authButton,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('dappAuthOriginField')),
      'https://unknown.example.com',
    );
    await tester.enterText(
      find.byKey(const Key('dappAuthMessageField')),
      'hello',
    );
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.ensureVisible(authButton);
    await tester.pumpAndSettle();
    await tester.tap(authButton);
    await tester.pumpAndSettle();

    expect(
      find.text(
        zh.tf('dapp_toast_no_connected_session', {
          'origin': 'https://unknown.example.com',
        }),
      ),
      findsOneWidget,
    );
  });

  testWidgets('remembered authorization policy auto-approves next request', (
    WidgetTester tester,
  ) async {
    final callbackPayloads = <Map<String, dynamic>>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          useMaterial3: true,
          splashFactory: NoSplash.splashFactory,
        ),

        home: Scaffold(
          body: DappHubPage(
            onAuthorizationResolved: (outcome) {
              callbackPayloads.add(outcome.toJson());
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _fillConnectForm(
      tester,
      name: 'Policy DApp',
      url: 'https://policy.example.com',
    );
    await _tapConnectButton(tester);

    final authButton = find.byKey(const Key('dappAuthRequestButton'));
    await tester.scrollUntilVisible(
      authButton,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('dappAuthOriginField')),
      'https://policy.example.com',
    );
    await tester.enterText(
      find.byKey(const Key('dappAuthMessageField')),
      'authorize policy test',
    );
    tester.testTextInput.hide();
    await tester.pumpAndSettle();

    await tester.tap(authButton);
    await tester.pumpAndSettle();

    expect(find.text(zh.t('dapp_auth_title')), findsOneWidget);
    await tester.tap(find.byKey(const Key('dappAuthRememberScopeField')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(zh.t('dapp_remember_10m')).last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '同意'));
    await tester.pumpAndSettle();

    await tester.tap(authButton);
    await tester.pumpAndSettle();

    expect(find.text(zh.t('dapp_auth_title')), findsNothing);
    final result = tester.widget<SelectableText>(
      find.byKey(const Key('dappAuthResultText')),
    );
    expect(result.data, contains('自动处理'));
    expect(result.data, contains('已同意'));
    expect(callbackPayloads.length, 2);
    expect(callbackPayloads.last['policyApplied'], isTrue);
    expect(callbackPayloads.last['requestType'], 'sign_message');
  });

  testWidgets(
    'remembered allow for send_transaction is bypassed when amount exceeds limit',
    (WidgetTester tester) async {
      await LocalWalletAccountVault().importPrivateKey(
        '0x0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
      );
      final sdk = _FakeSdk();
      final callbackPayloads = <Map<String, dynamic>>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            useMaterial3: true,
            splashFactory: NoSplash.splashFactory,
          ),

          home: Scaffold(
            body: DappHubPage(
              sdk: sdk,
              signerStrategy: SignerStrategy.localOnly,
              onAuthorizationResolved: (outcome) {
                callbackPayloads.add(outcome.toJson());
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _fillConnectForm(
        tester,
        name: 'Limit DApp',
        url: 'https://limit.example.com',
      );
      await _tapConnectButton(tester);

      final typeDropdown = find.byWidgetPredicate(
        (Widget widget) =>
            widget is DropdownButtonFormField &&
            widget.decoration.labelText == zh.t('dapp_auth_type'),
      );
      if (find.byType(Scrollable).evaluate().isNotEmpty) {
        await tester.scrollUntilVisible(
          typeDropdown,
          300,
          scrollable: find.byType(Scrollable).first,
        );
      } else {
        await tester.ensureVisible(typeDropdown);
      }
      await tester.pumpAndSettle();
      await tester.tap(typeDropdown);
      await tester.pumpAndSettle();
      await tester.tap(
        find.text(zh.t('dapp_auth_request_type_send_transaction')).last,
      );
      await tester.pumpAndSettle();

      final authButton = find.byKey(const Key('dappAuthRequestButton'));
      if (find.byType(Scrollable).evaluate().isNotEmpty) {
        await tester.scrollUntilVisible(
          authButton,
          300,
          scrollable: find.byType(Scrollable).first,
        );
      } else {
        await tester.ensureVisible(authButton);
      }
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('dappAuthOriginField')),
        'https://limit.example.com',
      );
      await tester.enterText(
        find.byKey(const Key('dappAuthToField')),
        '0x3333333333333333333333333333333333333333',
      );
      await tester.enterText(
        find.byKey(const Key('dappAuthAmountField')),
        '2.5',
      );
      tester.testTextInput.hide();
      await tester.pumpAndSettle();

      await tester.tap(authButton);
      await tester.pumpAndSettle();
      expect(find.text(zh.t('dapp_auth_title')), findsOneWidget);
      await tester.tap(find.byKey(const Key('dappAuthRememberScopeField')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(zh.t('dapp_remember_10m')).last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, '同意'));
      await tester.pumpAndSettle();

      expect(sdk.transferCallCount, 1);

      await tester.tap(authButton);
      await tester.pumpAndSettle();
      expect(find.text(zh.t('dapp_auth_title')), findsOneWidget);
      expect(find.textContaining('记忆策略未生效'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, '拒绝').last);
      await tester.pumpAndSettle();

      expect(sdk.transferCallCount, 1);
      expect(callbackPayloads.length, 2);
      expect(callbackPayloads.last['decision'], '已拒绝');
      expect(callbackPayloads.last['policyApplied'], isFalse);
      final policyNote = callbackPayloads.last['policyNote'] as String;
      expect(policyNote, contains('改为人工确认'));
      expect(policyNote, contains('超出自动放行上限'));
    },
  );

  testWidgets('default remember scope is once and keeps asking', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          useMaterial3: true,
          splashFactory: NoSplash.splashFactory,
        ),
        home: Scaffold(body: DappHubPage()),
      ),
    );
    await tester.pumpAndSettle();

    await _fillConnectForm(
      tester,
      name: 'Once DApp',
      url: 'https://once.example.com',
    );
    await _tapConnectButton(tester);

    final authButton = find.byKey(const Key('dappAuthRequestButton'));
    await tester.scrollUntilVisible(
      authButton,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('dappAuthOriginField')),
      'https://once.example.com',
    );
    await tester.enterText(
      find.byKey(const Key('dappAuthMessageField')),
      'once scope test',
    );
    tester.testTextInput.hide();
    await tester.pumpAndSettle();

    await tester.tap(authButton);
    await tester.pumpAndSettle();
    expect(find.text(zh.t('dapp_auth_title')), findsOneWidget);
    expect(find.textContaining(zh.t('dapp_remember_once')), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '同意'));
    await tester.pumpAndSettle();

    await tester.tap(authButton);
    await tester.pumpAndSettle();
    expect(find.text(zh.t('dapp_auth_title')), findsOneWidget);
  });

  testWidgets('approved send_transaction executes sdk transfer flow', (
    WidgetTester tester,
  ) async {
    await LocalWalletAccountVault().importPrivateKey(
      '0x0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
    );
    final sdk = _FakeSdk();

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          useMaterial3: true,
          splashFactory: NoSplash.splashFactory,
        ),

        home: Scaffold(
          body: DappHubPage(sdk: sdk, signerStrategy: SignerStrategy.localOnly),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _fillConnectForm(
      tester,
      name: 'Tx DApp',
      url: 'https://tx.example.com',
    );
    await _tapConnectButton(tester);

    final typeDropdown = find.byWidgetPredicate(
      (Widget widget) =>
          widget is DropdownButtonFormField &&
          widget.decoration.labelText == zh.t('dapp_auth_type'),
    );
    if (find.byType(Scrollable).evaluate().isNotEmpty) {
      await tester.scrollUntilVisible(
        typeDropdown,
        300,
        scrollable: find.byType(Scrollable).first,
      );
    } else {
      await tester.ensureVisible(typeDropdown);
    }
    await tester.pumpAndSettle();
    await tester.tap(typeDropdown);
    await tester.pumpAndSettle();
    await tester.tap(
      find.text(zh.t('dapp_auth_request_type_send_transaction')).last,
    );
    await tester.pumpAndSettle();

    final authButton = find.byKey(const Key('dappAuthRequestButton'));
    await tester.scrollUntilVisible(
      authButton,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('dappAuthOriginField')),
      'https://tx.example.com',
    );
    await tester.enterText(
      find.byKey(const Key('dappAuthToField')),
      '0x3333333333333333333333333333333333333333',
    );
    await tester.enterText(
      find.byKey(const Key('dappAuthAmountField')),
      '0.01',
    );
    await tester.enterText(
      find.byKey(const Key('dappAuthMemoField')),
      'from dapp',
    );
    tester.testTextInput.hide();
    await tester.pumpAndSettle();

    await tester.tap(authButton);
    await tester.pumpAndSettle();
    expect(find.text(zh.t('dapp_auth_title')), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, '同意'));
    await tester.pumpAndSettle();

    expect(sdk.transferCallCount, 1);
    final result = tester.widget<SelectableText>(
      find.byKey(const Key('dappAuthResultText')),
    );
    expect(result.data, contains('"status": "submitted"'));
    expect(result.data, contains('"txHash": "0xtesthash"'));
  });
}

class _FakeSdk implements NovovmWalletSdk {
  int transferCallCount = 0;

  @override
  String? get endpoint => null;

  @override
  Future<SdkHealth> healthCheck() async => const SdkHealth(
    available: true,
    version: 'test',
    transport: 'mock',
    sdkRoot: 'mock',
  );

  @override
  Future<List<String>> getSurfaceMap() async => const <String>[
    'wallet_getPortfolio',
    'wallet_getAssetBalance',
  ];

  @override
  Future<dynamic> callRpc({
    required String method,
    List<dynamic> params = const <dynamic>[],
  }) {
    throw UnimplementedError();
  }

  @override
  Future<Map<String, dynamic>> walletGetPortfolio({
    String? ucaId,
    String? walletAddress,
    List<String>? includeDomains,
  }) async {
    return <String, dynamic>{'items': <dynamic>[]};
  }

  @override
  Future<Map<String, dynamic>> walletGetAssetBalance({
    required String domain,
    required String chain,
    required String standard,
    required String assetId,
    required String owner,
  }) async {
    return <String, dynamic>{'balance': '0'};
  }

  @override
  Future<TransferBuildResult> walletBuildAssetTransfer(
    AssetTransferInput input,
  ) {
    throw UnimplementedError();
  }

  @override
  Future<TransferSubmitResult> walletSubmitAssetTransfer({
    required String domain,
    required String chain,
    required String signedPayload,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<TxStatusResult> walletGetAssetTxStatus({
    required String domain,
    required String chain,
    required String txHash,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<TransferWithSignerResult> walletTransferWithSigner({
    required AssetTransferInput transfer,
    required TransferSigner signer,
    bool waitForFinal = true,
    int pollIntervalMs = 1500,
    int maxPolls = 40,
  }) async {
    transferCallCount += 1;
    final sign = await Future<TransferSignResult>.value(
      signer(
        TransferSignRequest(
          domain: transfer.domain,
          chain: transfer.chain,
          unsignedPayload: '0xunsigned',
          signIntentId: 'intent_1',
          transfer: transfer,
        ),
      ),
    );
    return TransferWithSignerResult(
      built: TransferBuildResult(
        domain: transfer.domain,
        chain: transfer.chain,
        unsignedPayload: '0xunsigned',
        signIntentId: 'intent_1',
      ),
      sign: sign,
      submit: TransferSubmitResult(
        txHash: '0xtesthash',
        status: 'submitted',
        domain: transfer.domain,
        chain: transfer.chain,
      ),
      submitStatusSummary: const TxStatusSummary(
        rawStatus: 'submitted',
        canonicalStatus: CanonicalTxStatus.submitted,
        statusLabel: 'Transaction submitted',
      ),
      finalStatus: const TxStatusResult(
        status: 'confirmed',
        receipt: <String, String>{'status': '0x1'},
      ),
      finalStatusSummary: const TxStatusSummary(
        rawStatus: 'confirmed',
        canonicalStatus: CanonicalTxStatus.confirmed,
        statusLabel: 'Transaction confirmed',
      ),
    );
  }

  @override
  Future<String> submitTransfer({
    required String from,
    required String to,
    required String asset,
    required String amount,
  }) {
    throw UnimplementedError();
  }
}
