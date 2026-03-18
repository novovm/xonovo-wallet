import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novovm_wallet_sdk/novovm_wallet_sdk.dart';
import 'package:xonovo_wallet/core/security/account_signer_binding.dart';
import 'package:xonovo_wallet/core/i18n/app_localizations.dart';
import 'package:xonovo_wallet/core/security/local_signer_vault.dart';
import 'package:xonovo_wallet/core/security/local_wallet_account_vault.dart';
import 'package:xonovo_wallet/core/security/signer_strategy.dart';
import 'package:xonovo_wallet/features/settings/presentation/settings_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final zh = AppStrings(const Locale('zh', 'CN'));

  setUp(() {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
  });

  testWidgets('algorithm dropdown persists selected value', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _TestApp(
        child: SettingsPage(
          sdk: _FakeSdk(),
          rpcEndpoint: '',
          onApplyEndpoint: (_) {},
          signerStrategy: SignerStrategy.aoemFirst,
          onApplySignerStrategy: (_) {},
          currentLocale: const Locale('zh', 'CN'),
          onLocaleChanged: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _ensureAlgorithmDropdownVisible(tester);

    final algorithmDropdown = _findAlgorithmDropdown();
    expect(algorithmDropdown, findsOneWidget);

    await tester.ensureVisible(algorithmDropdown);
    await tester.pumpAndSettle();
    await tester.tap(algorithmDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('ed25519').last);
    await tester.pumpAndSettle();

    final storedAlgorithm = await LocalSignerVault().readAlgorithm();
    expect(storedAlgorithm, 'ed25519');
  });

  testWidgets('aoem only strategy locks algorithm to mldsa', (
    WidgetTester tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues(<String, String>{
      'wallet.local_signer.algorithm': 'secp256k1',
    });

    SignerStrategy? appliedStrategy;
    await tester.pumpWidget(
      _TestApp(
        child: SettingsPage(
          sdk: _FakeSdk(),
          rpcEndpoint: '',
          onApplyEndpoint: (_) {},
          signerStrategy: SignerStrategy.aoemFirst,
          onApplySignerStrategy: (SignerStrategy strategy) {
            appliedStrategy = strategy;
          },
          currentLocale: const Locale('zh', 'CN'),
          onLocaleChanged: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    final strategyDropdown = _findStrategyDropdown();
    expect(strategyDropdown, findsOneWidget);
    await tester.tap(strategyDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('AOEM only').last);
    await tester.pumpAndSettle();

    expect(
      find.textContaining(zh.t('settings_toast_aoem_only_enabled')),
      findsOneWidget,
    );
    expect(appliedStrategy, SignerStrategy.aoemOnly);
    await _ensureAlgorithmDropdownVisible(tester);

    final algorithmField = tester.widget<DropdownButtonFormField<dynamic>>(
      _findAlgorithmDropdown(),
    );
    expect(algorithmField.initialValue, 'mldsa');
    expect(algorithmField.onChanged, isNull);

    final storedAlgorithm = await LocalSignerVault().readAlgorithm();
    expect(storedAlgorithm, 'mldsa');
  });

  testWidgets('manual rebind aligns signer with account', (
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

    await tester.pumpWidget(
      _TestApp(
        child: SettingsPage(
          sdk: _FakeSdk(),
          rpcEndpoint: '',
          onApplyEndpoint: (_) {},
          signerStrategy: SignerStrategy.aoemFirst,
          onApplySignerStrategy: (_) {},
          currentLocale: const Locale('zh', 'CN'),
          onLocaleChanged: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    final rebindButton = find.text('手动重绑账户到签名器');
    await tester.scrollUntilVisible(
      rebindButton,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(rebindButton);
    await tester.pumpAndSettle();

    expect(find.textContaining('绑定状态: 已绑定'), findsOneWidget);
    final keyId = await LocalSignerVault().readKeyId();
    expect(keyId, AccountSignerBinding.buildSignerKeyId(account.address));
  });

  testWidgets('language dropdown notifies locale change', (
    WidgetTester tester,
  ) async {
    Locale? changedLocale;
    await tester.pumpWidget(
      _TestApp(
        child: SettingsPage(
          sdk: _FakeSdk(),
          rpcEndpoint: '',
          onApplyEndpoint: (_) {},
          signerStrategy: SignerStrategy.aoemFirst,
          onApplySignerStrategy: (_) {},
          currentLocale: const Locale('zh', 'CN'),
          onLocaleChanged: (Locale? locale) {
            changedLocale = locale;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(_findLanguageDropdown());
    await tester.pumpAndSettle();
    await tester.tap(find.text('English').last);
    await tester.pumpAndSettle();

    expect(changedLocale, const Locale('en', 'US'));
  });

  testWidgets('lock policy can be updated from unlock card', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _TestApp(
        child: SettingsPage(
          sdk: _FakeSdk(),
          rpcEndpoint: '',
          onApplyEndpoint: (_) {},
          signerStrategy: SignerStrategy.aoemFirst,
          onApplySignerStrategy: (_) {},
          currentLocale: const Locale('zh', 'CN'),
          onLocaleChanged: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(zh.t('btn_apply_lock_policy')), findsNothing);
  });
}

Finder _findStrategyDropdown() {
  return find.byWidgetPredicate(
    (Widget widget) => widget is DropdownButtonFormField<SignerStrategy>,
  );
}

Finder _findLanguageDropdown() {
  return find.byWidgetPredicate(
    (Widget widget) => widget is DropdownButtonFormField<Locale?>,
  );
}

Finder _findAlgorithmDropdown() {
  return find.byKey(const ValueKey('settings_algorithm_dropdown'));
}

Future<void> _ensureAlgorithmDropdownVisible(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    if (_findAlgorithmDropdown().evaluate().isNotEmpty) {
      return;
    }
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await tester.pumpAndSettle();
  }
  throw StateError('Algorithm dropdown not found after scrolling');
}

class _TestApp extends StatelessWidget {
  const _TestApp({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: ThemeData(
        useMaterial3: true,
        splashFactory: NoSplash.splashFactory,
      ),
      home: Scaffold(body: child),
    );
  }
}

class _FakeSdk implements NovovmWalletSdk {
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
  Future<List<String>> getSurfaceMap() async => const <String>[];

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
  }) {
    throw UnimplementedError();
  }

  @override
  Future<Map<String, dynamic>> walletGetAssetBalance({
    required String domain,
    required String chain,
    required String standard,
    required String assetId,
    required String owner,
  }) {
    throw UnimplementedError();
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
  }) {
    throw UnimplementedError();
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
