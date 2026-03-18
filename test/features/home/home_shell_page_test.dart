import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novovm_wallet_sdk/novovm_wallet_sdk.dart';
import 'package:xonovo_wallet/core/security/account_signer_binding.dart';
import 'package:xonovo_wallet/core/security/local_signer_vault.dart';
import 'package:xonovo_wallet/core/security/local_wallet_account_vault.dart';
import 'package:xonovo_wallet/features/home/presentation/home_shell_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues(<String, String>{
      'wallet.local_signer.key_id': 'local_key_1',
      'wallet.local_signer.algorithm': 'secp256k1',
    });
  });

  testWidgets('global binding banner can rebind account signer', (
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
      MaterialApp(
        theme: ThemeData(
          useMaterial3: true,
          splashFactory: NoSplash.splashFactory,
        ),

        home: HomeShellPage(
          sdkOverride: _FakeSdk(),
          currentLocale: const Locale('zh', 'CN'),
          onLocaleChanged: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('homeShellRebindButton')), findsOneWidget);

    await tester.tap(find.text('DApp').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('homeShellRebindButton')), findsOneWidget);

    await tester.tap(find.byKey(const Key('homeShellRebindButton')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('homeShellRebindButton')), findsNothing);
    final keyId = await LocalSignerVault().readKeyId();
    expect(keyId, AccountSignerBinding.buildSignerKeyId(account.address));
  });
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
