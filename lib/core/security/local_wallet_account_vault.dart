import 'dart:typed_data';

import 'package:bip32/bip32.dart' as bip32;
import 'package:bip39/bip39.dart' as bip39;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:web3dart/web3dart.dart';

enum WalletAccountSource {
  mnemonic,
  privateKey;

  String get persistedValue {
    switch (this) {
      case WalletAccountSource.mnemonic:
        return 'mnemonic';
      case WalletAccountSource.privateKey:
        return 'private_key';
    }
  }

  String get label {
    switch (this) {
      case WalletAccountSource.mnemonic:
        return '助记词';
      case WalletAccountSource.privateKey:
        return '私钥';
    }
  }

  static WalletAccountSource fromPersisted(String? value) {
    switch (value) {
      case 'private_key':
        return WalletAccountSource.privateKey;
      case 'mnemonic':
      default:
        return WalletAccountSource.mnemonic;
    }
  }
}

class WalletAccountProfile {
  const WalletAccountProfile({
    required this.source,
    required this.address,
    required this.privateKeyHex,
    this.mnemonic,
  });

  final WalletAccountSource source;
  final String address;
  final String privateKeyHex;
  final String? mnemonic;

  bool get hasMnemonic => mnemonic != null && mnemonic!.trim().isNotEmpty;

  String get privateKeyPreview {
    if (privateKeyHex.length < 16) {
      return privateKeyHex;
    }
    final head = privateKeyHex.substring(0, 10);
    final tail = privateKeyHex.substring(privateKeyHex.length - 6);
    return '$head...$tail';
  }
}

class LocalWalletAccountVault {
  LocalWalletAccountVault({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const String defaultEvmDerivationPath = "m/44'/60'/0'/0/0";

  static const String _sourceKey = 'wallet.account.source';
  static const String _addressKey = 'wallet.account.address';
  static const String _mnemonicKey = 'wallet.account.mnemonic';
  static const String _privateKeyKey = 'wallet.account.private_key_hex';

  final FlutterSecureStorage _storage;

  Future<WalletAccountProfile?> readAccount() async {
    final sourceValue = await _storage.read(key: _sourceKey);
    final address = (await _storage.read(key: _addressKey))?.trim() ?? '';
    final privateKeyHex =
        (await _storage.read(key: _privateKeyKey))?.trim() ?? '';
    final mnemonic = (await _storage.read(key: _mnemonicKey))?.trim();

    if (address.isEmpty || privateKeyHex.isEmpty) {
      return null;
    }
    return WalletAccountProfile(
      source: WalletAccountSource.fromPersisted(sourceValue),
      address: address,
      privateKeyHex: privateKeyHex,
      mnemonic: mnemonic?.isEmpty == true ? null : mnemonic,
    );
  }

  Future<String?> readAddress() async {
    final address = (await _storage.read(key: _addressKey))?.trim() ?? '';
    return address.isEmpty ? null : address;
  }

  Future<WalletAccountProfile> createMnemonicAccount({int wordCount = 12}) {
    final strength = _mnemonicStrengthFromWordCount(wordCount);
    final mnemonic = bip39.generateMnemonic(strength: strength);
    return importMnemonic(mnemonic);
  }

  Future<WalletAccountProfile> importMnemonic(String mnemonic) async {
    final normalizedMnemonic = _normalizeMnemonic(mnemonic);
    final privateKeyHex = _derivePrivateKeyFromMnemonic(normalizedMnemonic);
    final address = _deriveAddressFromPrivateKey(privateKeyHex);
    await _storage.write(
      key: _sourceKey,
      value: WalletAccountSource.mnemonic.persistedValue,
    );
    await _storage.write(key: _mnemonicKey, value: normalizedMnemonic);
    await _storage.write(key: _privateKeyKey, value: privateKeyHex);
    await _storage.write(key: _addressKey, value: address);
    return WalletAccountProfile(
      source: WalletAccountSource.mnemonic,
      address: address,
      privateKeyHex: privateKeyHex,
      mnemonic: normalizedMnemonic,
    );
  }

  Future<WalletAccountProfile> importPrivateKey(String privateKeyHex) async {
    final normalizedPrivateKey = _normalizePrivateKey(privateKeyHex);
    final address = _deriveAddressFromPrivateKey(normalizedPrivateKey);
    await _storage.write(
      key: _sourceKey,
      value: WalletAccountSource.privateKey.persistedValue,
    );
    await _storage.delete(key: _mnemonicKey);
    await _storage.write(key: _privateKeyKey, value: normalizedPrivateKey);
    await _storage.write(key: _addressKey, value: address);
    return WalletAccountProfile(
      source: WalletAccountSource.privateKey,
      address: address,
      privateKeyHex: normalizedPrivateKey,
    );
  }

  Future<void> clear() async {
    await _storage.delete(key: _sourceKey);
    await _storage.delete(key: _mnemonicKey);
    await _storage.delete(key: _privateKeyKey);
    await _storage.delete(key: _addressKey);
  }

  String _normalizeMnemonic(String value) {
    final words = value
        .trim()
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();
    if (words.length < 12) {
      throw const FormatException('助记词至少需要 12 个单词');
    }
    final normalized = words.join(' ');
    if (!bip39.validateMnemonic(normalized)) {
      throw const FormatException('助记词格式无效（需符合 BIP39 英文词表）');
    }
    return normalized;
  }

  String _normalizePrivateKey(String value) {
    final normalized = value.trim().toLowerCase().replaceFirst('0x', '');
    final isHex = RegExp(r'^[0-9a-f]+$').hasMatch(normalized);
    if (!isHex || normalized.length != 64) {
      throw const FormatException('私钥必须是 64 位十六进制字符串');
    }
    return normalized;
  }

  String _derivePrivateKeyFromMnemonic(String mnemonic) {
    final seed = Uint8List.fromList(bip39.mnemonicToSeed(mnemonic));
    final root = bip32.BIP32.fromSeed(seed);
    final child = root.derivePath(defaultEvmDerivationPath);
    final privateKeyBytes = child.privateKey;
    if (privateKeyBytes == null || privateKeyBytes.length != 32) {
      throw StateError('无法从助记词派生私钥');
    }
    return _bytesToHex(privateKeyBytes);
  }

  String _deriveAddressFromPrivateKey(String privateKeyHex) {
    final credentials = EthPrivateKey.fromHex(privateKeyHex);
    final address = credentials.address;
    return address.hexEip55;
  }

  int _mnemonicStrengthFromWordCount(int wordCount) {
    switch (wordCount) {
      case 12:
        return 128;
      case 15:
        return 160;
      case 18:
        return 192;
      case 21:
        return 224;
      case 24:
        return 256;
      default:
        throw ArgumentError.value(
          wordCount,
          'wordCount',
          'must be one of 12/15/18/21/24',
        );
    }
  }

  String _bytesToHex(List<int> bytes) {
    final buffer = StringBuffer();
    for (final value in bytes) {
      buffer.write(value.toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }
}
