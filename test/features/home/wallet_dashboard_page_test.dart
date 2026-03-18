import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novovm_wallet_sdk/novovm_wallet_sdk.dart';
import 'package:xonovo_wallet/core/security/account_signer_binding.dart';
import 'package:xonovo_wallet/core/i18n/app_localizations.dart';
import 'package:xonovo_wallet/core/security/local_signer_vault.dart';
import 'package:xonovo_wallet/core/security/local_wallet_account_vault.dart';
import 'package:xonovo_wallet/core/security/signer_strategy.dart';
import 'package:xonovo_wallet/features/home/presentation/wallet_dashboard_page.dart';

Future<void> scrollToWidget(WidgetTester tester, Finder finder) async {
  try {
    await tester.ensureVisible(finder);
    return;
  } catch (err) {
    if (err is! StateError) {
      rethrow;
    }
  }

  final scrollables = find.byType(Scrollable);
  if (scrollables.evaluate().isNotEmpty) {
    try {
      await tester.scrollUntilVisible(
        finder,
        260,
        scrollable: scrollables.first,
      );
      return;
    } catch (err) {
      if (err is! StateError) {
        rethrow;
      }
    }
  }
  try {
    await tester.ensureVisible(finder);
  } catch (err) {
    if (err is! StateError) {
      rethrow;
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final zh = AppStrings(const Locale('zh', 'CN'));

  setUp(() {
    FlutterSecureStorage.setMockInitialValues(<String, String>{
      'wallet.local_signer.key_id': 'local_key_1',
      'wallet.local_signer.algorithm': 'secp256k1',
    });
  });

  testWidgets('cancel in risk confirmation does not submit transfer', (
    WidgetTester tester,
  ) async {
    final sdk = _FakeSdk();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          useMaterial3: true,
          splashFactory: NoSplash.splashFactory,
        ),

        home: Scaffold(
          body: WalletDashboardPage(
            sdk: sdk,
            signerStrategy: SignerStrategy.aoemFirst,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final runButton = find.text(zh.t('btn_execute_transfer'));
    await scrollToWidget(tester, runButton);
    await tester.pumpAndSettle();
    await tester.tap(runButton);
    await tester.pumpAndSettle();

    expect(
      find.text(zh.t('wallet_dialog_transfer_risk_title')),
      findsOneWidget,
    );
    expect(
      find.textContaining('${zh.t('wallet_label_domain')}: evm_plugin'),
      findsOneWidget,
    );

    await tester.tap(
      find.widgetWithText(TextButton, zh.t('wallet_btn_cancel')),
    );
    await tester.pumpAndSettle();

    expect(sdk.transferCallCount, 0);
    expect(
      find.textContaining(
        '${zh.t('wallet_msg_cancelled_prefix')}${zh.t('wallet_msg_cancel_before_sign')}',
      ),
      findsOneWidget,
    );
  });

  testWidgets('confirm in risk confirmation submits transfer', (
    WidgetTester tester,
  ) async {
    final sdk = _FakeSdk();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          useMaterial3: true,
          splashFactory: NoSplash.splashFactory,
        ),

        home: Scaffold(
          body: WalletDashboardPage(
            sdk: sdk,
            signerStrategy: SignerStrategy.aoemFirst,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final runButton = find.text(zh.t('btn_execute_transfer'));
    await scrollToWidget(tester, runButton);
    await tester.pumpAndSettle();
    await tester.tap(runButton);
    await tester.pumpAndSettle();

    await tester.tap(
      find.widgetWithText(FilledButton, zh.t('wallet_btn_sign_and_submit')),
    );
    await tester.pumpAndSettle();

    expect(sdk.transferCallCount, 1);
    expect(find.textContaining('"txHash": "0xtesthash"'), findsOneWidget);
  });

  testWidgets('import private key updates active from address', (
    WidgetTester tester,
  ) async {
    final sdk = _FakeSdk();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          useMaterial3: true,
          splashFactory: NoSplash.splashFactory,
        ),

        home: Scaffold(
          body: WalletDashboardPage(
            sdk: sdk,
            signerStrategy: SignerStrategy.aoemFirst,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final privateKeyFieldLabel = find.text(zh.t('hint_private_key'));
    await scrollToWidget(tester, privateKeyFieldLabel);

    const privateKey =
        '0x0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
    await tester.enterText(
      find.byWidgetPredicate(
        (Widget widget) =>
            widget is TextField &&
            widget.decoration?.labelText == zh.t('hint_private_key'),
      ),
      privateKey,
    );
    final importButton = find.text(zh.t('btn_import_private_key'));
    await scrollToWidget(tester, importButton);
    await tester.tap(importButton);
    await tester.pumpAndSettle();

    expect(find.textContaining(zh.t('wallet_label_source')), findsOneWidget);
    expect(find.textContaining('account_'), findsAtLeastNWidgets(1));

    await scrollToWidget(tester, find.text(zh.t('wallet_label_from')));
    await tester.pumpAndSettle();
    final fromField = tester.widget<TextField>(
      find.byWidgetPredicate(
        (Widget widget) =>
            widget is TextField &&
            widget.decoration?.labelText == zh.t('wallet_label_from'),
      ),
    );
    final fromText = fromField.controller!.text;
    expect(fromText.startsWith('0x'), isTrue);
    expect(fromText.length, 42);

    final runButton = find.text(zh.t('btn_execute_transfer'));
    await scrollToWidget(tester, runButton);
    await tester.pumpAndSettle();
    await tester.tap(runButton);
    await tester.pumpAndSettle();

    expect(find.textContaining('account_'), findsAtLeastNWidgets(1));
    await tester.tap(
      find.widgetWithText(TextButton, zh.t('wallet_btn_cancel')),
    );
    await tester.pumpAndSettle();
  });

  testWidgets('transfer prompts one-click rebind on signer mismatch', (
    WidgetTester tester,
  ) async {
    final sdk = _FakeSdk();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          useMaterial3: true,
          splashFactory: NoSplash.splashFactory,
        ),

        home: Scaffold(
          body: WalletDashboardPage(
            sdk: sdk,
            signerStrategy: SignerStrategy.aoemFirst,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final privateKeyFieldLabel = find.text(zh.t('hint_private_key'));
    await scrollToWidget(tester, privateKeyFieldLabel);
    await tester.enterText(
      find.byWidgetPredicate(
        (Widget widget) =>
            widget is TextField &&
            widget.decoration?.labelText == zh.t('hint_private_key'),
      ),
      '0x0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
    );
    final importButton = find.text(zh.t('btn_import_private_key'));
    await scrollToWidget(tester, importButton);
    await tester.tap(importButton);
    await tester.pumpAndSettle();

    await LocalSignerVault().setSecretBase64(
      'd3Jvbmdfc2lnbmVyX3NlY3JldA==',
      keyId: 'local_key_1',
      algorithm: 'secp256k1',
    );

    final runButton = find.text(zh.t('btn_execute_transfer'));
    await scrollToWidget(tester, runButton);
    await tester.pumpAndSettle();
    await tester.tap(runButton);
    await tester.pumpAndSettle();

    expect(
      find.textContaining(zh.t('wallet_msg_binding_mismatch_title')),
      findsOneWidget,
    );
    await tester.tap(
      find.widgetWithText(FilledButton, zh.t('wallet_btn_rebind_and_continue')),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(zh.t('wallet_dialog_transfer_risk_title')),
      findsOneWidget,
    );
    expect(find.textContaining('account_'), findsAtLeastNWidgets(1));
    await tester.tap(
      find.widgetWithText(TextButton, zh.t('wallet_btn_cancel')),
    );
    await tester.pumpAndSettle();
  });

  testWidgets('shows binding reminder card and rebinds from reminder action', (
    WidgetTester tester,
  ) async {
    final account = await LocalWalletAccountVault().importPrivateKey(
      '0x0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
    );
    await LocalSignerVault().setSecretBase64(
      'd3Jvbmdfc2VjcmV0',
      keyId: 'local_key_1',
      algorithm: 'secp256k1',
    );

    final sdk = _FakeSdk();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          useMaterial3: true,
          splashFactory: NoSplash.splashFactory,
        ),

        home: Scaffold(
          body: WalletDashboardPage(
            sdk: sdk,
            signerStrategy: SignerStrategy.aoemFirst,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final reminderTitle = find.text(zh.t('account_signer_unbound_title'));
    await scrollToWidget(tester, reminderTitle);
    await tester.pumpAndSettle();
    expect(reminderTitle, findsOneWidget);

    await tester.tap(find.text(zh.t('rebind_now')));
    await tester.pumpAndSettle();

    expect(find.text(zh.t('account_signer_unbound_title')), findsNothing);
    final keyId = await LocalSignerVault().readKeyId();
    expect(keyId, AccountSignerBinding.buildSignerKeyId(account.address));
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
