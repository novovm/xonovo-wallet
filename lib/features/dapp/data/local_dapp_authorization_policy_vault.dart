import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../domain/dapp_authorization.dart';
import '../domain/dapp_authorization_policy.dart';

class LocalDappAuthorizationPolicyVault {
  LocalDappAuthorizationPolicyVault({
    FlutterSecureStorage? storage,
    DateTime Function()? nowProvider,
  }) : _storage = storage ?? const FlutterSecureStorage(),
       _nowProvider = nowProvider ?? _defaultNowProvider;

  static const String _key = 'wallet.dapp.auth_policy.v1';

  final FlutterSecureStorage _storage;
  final DateTime Function() _nowProvider;

  Future<DappAuthorizationPolicy> readPolicy({
    required String origin,
    required DappAuthorizationType type,
  }) async {
    final all = await _readAllRaw();
    final policyKey = _buildPolicyKey(origin: origin, type: type);
    final record = all[policyKey];
    if (record == null) {
      return DappAuthorizationPolicy.askEveryTime;
    }

    final expiresAtUtc = record.expiresAtUtc;
    if (expiresAtUtc != null && !_nowProvider().isBefore(expiresAtUtc)) {
      all.remove(policyKey);
      await _writeAllRaw(all);
      return DappAuthorizationPolicy.askEveryTime;
    }
    return DappAuthorizationPolicy.fromPersisted(record.policyPersisted);
  }

  Future<void> writePolicy({
    required String origin,
    required DappAuthorizationType type,
    required DappAuthorizationPolicy policy,
    Duration? ttl,
  }) async {
    if (policy == DappAuthorizationPolicy.askEveryTime) {
      await clearPolicy(origin: origin, type: type);
      return;
    }
    final all = await _readAllRaw();
    final policyKey = _buildPolicyKey(origin: origin, type: type);
    all[policyKey] = _StoredPolicy(
      policyPersisted: policy.persistedValue,
      expiresAtIso8601: ttl == null
          ? null
          : _nowProvider().add(ttl).toUtc().toIso8601String(),
    );
    await _writeAllRaw(all);
  }

  Future<void> clearPolicy({
    required String origin,
    required DappAuthorizationType type,
  }) async {
    final all = await _readAllRaw();
    all.remove(_buildPolicyKey(origin: origin, type: type));
    await _writeAllRaw(all);
  }

  Future<void> clearPoliciesForOrigin(String origin) async {
    final all = await _readAllRaw();
    final keys = <String>[];
    for (final key in all.keys) {
      if (key.startsWith('$origin|')) {
        keys.add(key);
      }
    }
    for (final key in keys) {
      all.remove(key);
    }
    await _writeAllRaw(all);
  }

  String _buildPolicyKey({
    required String origin,
    required DappAuthorizationType type,
  }) {
    return '$origin|${type.label}';
  }

  Future<Map<String, _StoredPolicy>> _readAllRaw() async {
    final raw = await _storage.read(key: _key);
    if (raw == null || raw.trim().isEmpty) {
      return <String, _StoredPolicy>{};
    }
    final decoded = jsonDecode(raw);
    if (decoded is! Map) {
      return <String, _StoredPolicy>{};
    }
    final result = <String, _StoredPolicy>{};
    for (final entry in decoded.entries) {
      final key = entry.key.toString();
      if (key.trim().isEmpty) {
        continue;
      }
      final record = _StoredPolicy.tryParse(entry.value);
      if (record == null) {
        continue;
      }
      result[key] = record;
    }
    return result;
  }

  Future<void> _writeAllRaw(Map<String, _StoredPolicy> data) async {
    if (data.isEmpty) {
      await _storage.delete(key: _key);
      return;
    }
    final payload = <String, Map<String, dynamic>>{};
    for (final entry in data.entries) {
      payload[entry.key] = entry.value.toJson();
    }
    await _storage.write(key: _key, value: jsonEncode(payload));
  }

  static DateTime _defaultNowProvider() => DateTime.now().toUtc();
}

class _StoredPolicy {
  const _StoredPolicy({required this.policyPersisted, this.expiresAtIso8601});

  final String policyPersisted;
  final String? expiresAtIso8601;

  DateTime? get expiresAtUtc {
    final value = expiresAtIso8601?.trim();
    if (value == null || value.isEmpty) {
      return null;
    }
    final parsed = DateTime.tryParse(value);
    if (parsed == null) {
      return null;
    }
    return parsed.toUtc();
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'policy': policyPersisted,
      if (expiresAtIso8601 != null) 'expiresAtIso8601': expiresAtIso8601,
    };
  }

  static _StoredPolicy? tryParse(dynamic input) {
    if (input is String) {
      final policy = input.trim();
      if (policy.isEmpty) {
        return null;
      }
      return _StoredPolicy(policyPersisted: policy);
    }
    if (input is! Map) {
      return null;
    }
    final rawPolicy = input['policy']?.toString().trim() ?? '';
    if (rawPolicy.isEmpty) {
      return null;
    }
    final expiresAt = input['expiresAtIso8601']?.toString().trim();
    return _StoredPolicy(
      policyPersisted: rawPolicy,
      expiresAtIso8601: expiresAt == null || expiresAt.isEmpty
          ? null
          : expiresAt,
    );
  }
}
