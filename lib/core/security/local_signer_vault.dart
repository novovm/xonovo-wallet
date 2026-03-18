import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'signer_strategy.dart';

class LocalSignerVault {
  LocalSignerVault({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const String defaultKeyId = 'local_key_1';
  static const String defaultAlgorithm = 'secp256k1';

  static const String _secretKey = 'wallet.local_signer.secret_b64';
  static const String _keyIdKey = 'wallet.local_signer.key_id';
  static const String _algorithmKey = 'wallet.local_signer.algorithm';
  static const String _strategyKey = 'wallet.local_signer.strategy';

  final FlutterSecureStorage _storage;

  Future<bool> hasSignerSecret() async {
    final secret = await _storage.read(key: _secretKey);
    return secret != null && secret.trim().isNotEmpty;
  }

  Future<String?> readSecretBase64() async {
    final secret = await _storage.read(key: _secretKey);
    if (secret == null || secret.trim().isEmpty) {
      return null;
    }
    return secret.trim();
  }

  Future<String> getOrCreateSecretBase64() async {
    final existing = await _storage.read(key: _secretKey);
    if (existing != null && existing.trim().isNotEmpty) {
      return existing.trim();
    }
    final generated = _generateSecretBase64();
    await _storage.write(key: _secretKey, value: generated);
    await _storage.write(key: _keyIdKey, value: defaultKeyId);
    await _storage.write(key: _algorithmKey, value: defaultAlgorithm);
    return generated;
  }

  Future<void> setSecretBase64(
    String value, {
    String keyId = defaultKeyId,
    String algorithm = defaultAlgorithm,
  }) async {
    final normalized = value.trim();
    if (normalized.isEmpty) {
      throw ArgumentError.value(value, 'value', 'secret cannot be empty');
    }
    await _storage.write(key: _secretKey, value: normalized);
    await _storage.write(
      key: _keyIdKey,
      value: keyId.trim().isEmpty ? defaultKeyId : keyId.trim(),
    );
    await _storage.write(
      key: _algorithmKey,
      value: algorithm.trim().isEmpty ? defaultAlgorithm : algorithm.trim(),
    );
  }

  Future<void> clear() async {
    await _storage.delete(key: _secretKey);
    await _storage.delete(key: _keyIdKey);
    await _storage.delete(key: _algorithmKey);
  }

  Future<String> readKeyId() async {
    final keyId = await _storage.read(key: _keyIdKey);
    return (keyId == null || keyId.trim().isEmpty)
        ? defaultKeyId
        : keyId.trim();
  }

  Future<String> readAlgorithm() async {
    final algorithm = await _storage.read(key: _algorithmKey);
    return (algorithm == null || algorithm.trim().isEmpty)
        ? defaultAlgorithm
        : algorithm.trim();
  }

  Future<void> writeAlgorithm(String algorithm) async {
    final normalized = algorithm.trim().isEmpty
        ? defaultAlgorithm
        : algorithm.trim();
    await _storage.write(key: _algorithmKey, value: normalized);
  }

  Future<SignerStrategy> readSignerStrategy() async {
    final value = await _storage.read(key: _strategyKey);
    return SignerStrategy.fromPersisted(value);
  }

  Future<void> writeSignerStrategy(SignerStrategy strategy) async {
    await _storage.write(key: _strategyKey, value: strategy.persistedValue);
  }

  String _generateSecretBase64() {
    final random = Random.secure();
    final bytes = List<int>.generate(32, (_) => random.nextInt(256));
    return base64Encode(bytes);
  }
}
