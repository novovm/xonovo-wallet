import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xonovo_wallet/core/security/account_signer_binding.dart';
import 'package:xonovo_wallet/core/security/local_signer_vault.dart';
import 'package:xonovo_wallet/core/security/local_wallet_account_vault.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
  });

  test('buildSignerKeyId uses address suffix', () {
    final keyId = AccountSignerBinding.buildSignerKeyId(
      '0x111122223333444455556666777788889999AaAa',
    );
    expect(keyId, 'account_9999aaaa');
  });

  test('privateKeyHexToBase64 converts valid key', () {
    final out = AccountSignerBinding.privateKeyHexToBase64(
      '0x0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
    );
    expect(out, isNotEmpty);
  });

  test('bindAccountToSigner writes signer secret and key id', () async {
    final signerVault = LocalSignerVault();
    final account = await LocalWalletAccountVault().importPrivateKey(
      '0x0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
    );

    await AccountSignerBinding.bindAccountToSigner(
      signerVault: signerVault,
      account: account,
      algorithm: 'secp256k1',
    );

    expect(await signerVault.hasSignerSecret(), isTrue);
    final keyId = await signerVault.readKeyId();
    expect(keyId, AccountSignerBinding.buildSignerKeyId(account.address));
  });
}
