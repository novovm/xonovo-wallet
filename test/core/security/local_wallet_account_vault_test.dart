import 'package:bip39/bip39.dart' as bip39;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xonovo_wallet/core/security/local_wallet_account_vault.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
  });

  test('createMnemonicAccount persists mnemonic profile', () async {
    final vault = LocalWalletAccountVault();
    final profile = await vault.createMnemonicAccount();

    expect(profile.source, WalletAccountSource.mnemonic);
    expect(profile.address.startsWith('0x'), isTrue);
    expect(profile.address.length, 42);
    expect(profile.mnemonic, isNotNull);
    expect(bip39.validateMnemonic(profile.mnemonic!), isTrue);

    final stored = await vault.readAccount();
    expect(stored, isNotNull);
    expect(stored!.address, profile.address);
    expect(stored.source, WalletAccountSource.mnemonic);
  });

  test('importMnemonic uses BIP39/BIP32 standard path vector', () async {
    final vault = LocalWalletAccountVault();
    final profile = await vault.importMnemonic(
      'test test test test test test test test test test test junk',
    );

    expect(
      profile.privateKeyHex,
      'ac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80',
    );
    expect(
      profile.address.toLowerCase(),
      '0xf39fd6e51aad88f6f4ce6ab8827279cfffb92266',
    );
  });

  test('importPrivateKey stores private key profile', () async {
    final vault = LocalWalletAccountVault();
    final profile = await vault.importPrivateKey(
      '0x0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
    );

    expect(profile.source, WalletAccountSource.privateKey);
    expect(profile.address.startsWith('0x'), isTrue);
    expect(profile.mnemonic, isNull);

    final stored = await vault.readAccount();
    expect(stored, isNotNull);
    expect(stored!.source, WalletAccountSource.privateKey);
    expect(stored.privateKeyHex.length, 64);
  });

  test('importMnemonic rejects less than 12 words', () async {
    final vault = LocalWalletAccountVault();

    expect(
      () => vault.importMnemonic('alpha beta gamma'),
      throwsA(isA<FormatException>()),
    );
  });

  test('importPrivateKey rejects invalid hex length', () async {
    final vault = LocalWalletAccountVault();

    expect(
      () => vault.importPrivateKey('0x1234'),
      throwsA(isA<FormatException>()),
    );
  });
}
