import 'dart:convert';

import 'local_signer_vault.dart';
import 'local_wallet_account_vault.dart';

class AccountSignerBinding {
  static String buildSignerKeyId(String address) {
    final normalized = address.trim().toLowerCase().replaceFirst('0x', '');
    if (normalized.isEmpty) {
      throw const FormatException('address cannot be empty');
    }
    final suffix = normalized.length > 8
        ? normalized.substring(normalized.length - 8)
        : normalized;
    return 'account_$suffix';
  }

  static String privateKeyHexToBase64(String privateKeyHex) {
    final normalized = privateKeyHex.trim().toLowerCase().replaceFirst(
      '0x',
      '',
    );
    final isValid = RegExp(r'^[0-9a-f]{64}$').hasMatch(normalized);
    if (!isValid) {
      throw const FormatException('private key must be 64 hex chars');
    }
    final bytes = <int>[];
    for (int i = 0; i < normalized.length; i += 2) {
      bytes.add(int.parse(normalized.substring(i, i + 2), radix: 16));
    }
    return base64Encode(bytes);
  }

  static Future<void> bindAccountToSigner({
    required LocalSignerVault signerVault,
    required WalletAccountProfile account,
    String? algorithm,
  }) async {
    final normalizedAlgorithm = (algorithm ?? '').trim().toLowerCase();
    final effectiveAlgorithm = normalizedAlgorithm.isEmpty
        ? LocalSignerVault.defaultAlgorithm
        : normalizedAlgorithm;
    final keyId = buildSignerKeyId(account.address);
    final secretB64 = privateKeyHexToBase64(account.privateKeyHex);
    await signerVault.setSecretBase64(
      secretB64,
      keyId: keyId,
      algorithm: effectiveAlgorithm,
    );
  }
}
