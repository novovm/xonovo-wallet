import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class LocalDappNavigationPolicyVault {
  LocalDappNavigationPolicyVault({
    FlutterSecureStorage? storage,
    DateTime Function()? nowProvider,
  }) : _storage = storage ?? const FlutterSecureStorage(),
       _nowProvider = nowProvider ?? _defaultNowProvider;

  static const String _key = 'wallet.dapp.navigation_policy.v1';
  final FlutterSecureStorage _storage;
  final DateTime Function() _nowProvider;

  Future<Set<String>> readAllowedCrossOriginHosts({
    Set<String> fallbackHosts = const <String>{},
  }) async {
    final record = await _readRecord();
    if (record.allowedCrossOriginHosts.isEmpty) {
      return normalizeNavigationHostAllowList(fallbackHosts);
    }
    return record.allowedCrossOriginHosts;
  }

  Future<void> writeAllowedCrossOriginHosts(Set<String> hosts) async {
    final record = await _readRecord();
    record.allowedCrossOriginHosts = normalizeNavigationHostAllowList(hosts);
    await _writeRecord(record);
  }

  Future<bool> hasRememberedCrossOriginApproval({
    required String sessionOrigin,
    required String targetHost,
  }) async {
    final normalizedOrigin = normalizeNavigationSessionOrigin(sessionOrigin);
    final normalizedHost = normalizeSingleNavigationHost(targetHost);
    if (normalizedOrigin.isEmpty || normalizedHost.isEmpty) {
      return false;
    }

    final record = await _readRecord();
    final key = _buildRememberedApprovalKey(
      sessionOrigin: normalizedOrigin,
      targetHost: normalizedHost,
    );
    final remembered = record.rememberedApprovals[key];
    if (remembered == null) {
      return false;
    }
    final expiresAtUtc = remembered.expiresAtUtc;
    if (expiresAtUtc == null || !_nowProvider().isBefore(expiresAtUtc)) {
      record.rememberedApprovals.remove(key);
      await _writeRecord(record);
      return false;
    }
    return true;
  }

  Future<void> rememberCrossOriginApproval({
    required String sessionOrigin,
    required String targetHost,
    required Duration ttl,
  }) async {
    if (ttl <= Duration.zero) {
      return;
    }
    final normalizedOrigin = normalizeNavigationSessionOrigin(sessionOrigin);
    final normalizedHost = normalizeSingleNavigationHost(targetHost);
    if (normalizedOrigin.isEmpty || normalizedHost.isEmpty) {
      return;
    }

    final record = await _readRecord();
    final key = _buildRememberedApprovalKey(
      sessionOrigin: normalizedOrigin,
      targetHost: normalizedHost,
    );
    record.rememberedApprovals[key] = _StoredRememberedApproval(
      expiresAtIso8601: _nowProvider().add(ttl).toUtc().toIso8601String(),
    );
    await _writeRecord(record);
  }

  Future<void> clearRememberedCrossOriginApprovals() async {
    final record = await _readRecord();
    if (record.rememberedApprovals.isEmpty) {
      return;
    }
    record.rememberedApprovals.clear();
    await _writeRecord(record);
  }

  Future<void> clearRememberedCrossOriginApproval({
    required String sessionOrigin,
    required String targetHost,
  }) async {
    final normalizedOrigin = normalizeNavigationSessionOrigin(sessionOrigin);
    final normalizedHost = normalizeSingleNavigationHost(targetHost);
    if (normalizedOrigin.isEmpty || normalizedHost.isEmpty) {
      return;
    }

    final key = _buildRememberedApprovalKey(
      sessionOrigin: normalizedOrigin,
      targetHost: normalizedHost,
    );
    final record = await _readRecord();
    final removed = record.rememberedApprovals.remove(key);
    if (removed != null) {
      await _writeRecord(record);
    }
  }

  Future<void> clearRememberedCrossOriginApprovalsForSessionOrigin({
    required String sessionOrigin,
  }) async {
    final normalizedOrigin = normalizeNavigationSessionOrigin(sessionOrigin);
    if (normalizedOrigin.isEmpty) {
      return;
    }

    final record = await _readRecord();
    if (record.rememberedApprovals.isEmpty) {
      return;
    }

    var removedAny = false;
    final keys = record.rememberedApprovals.keys.toList();
    for (final key in keys) {
      final parsedKey = _parseRememberedApprovalKey(key);
      if (parsedKey == null) {
        continue;
      }
      if (parsedKey.sessionOrigin != normalizedOrigin) {
        continue;
      }
      record.rememberedApprovals.remove(key);
      removedAny = true;
    }
    if (removedAny) {
      await _writeRecord(record);
    }
  }

  Future<List<DappRememberedCrossOriginApproval>>
  readRememberedCrossOriginApprovals() async {
    final record = await _readRecord();
    if (record.rememberedApprovals.isEmpty) {
      return const <DappRememberedCrossOriginApproval>[];
    }

    final now = _nowProvider();
    var hasMutation = false;
    final approvals = <DappRememberedCrossOriginApproval>[];
    final keys = record.rememberedApprovals.keys.toList();
    for (final key in keys) {
      final stored = record.rememberedApprovals[key];
      if (stored == null) {
        continue;
      }
      final parsedKey = _parseRememberedApprovalKey(key);
      final expiresAtUtc = stored.expiresAtUtc;
      if (parsedKey == null ||
          expiresAtUtc == null ||
          !now.isBefore(expiresAtUtc)) {
        record.rememberedApprovals.remove(key);
        hasMutation = true;
        continue;
      }
      approvals.add(
        DappRememberedCrossOriginApproval(
          sessionOrigin: parsedKey.sessionOrigin,
          targetHost: parsedKey.targetHost,
          expiresAtUtc: expiresAtUtc,
        ),
      );
    }
    approvals.sort((a, b) {
      final byExpiry = a.expiresAtUtc.compareTo(b.expiresAtUtc);
      if (byExpiry != 0) {
        return byExpiry;
      }
      final byOrigin = a.sessionOrigin.compareTo(b.sessionOrigin);
      if (byOrigin != 0) {
        return byOrigin;
      }
      return a.targetHost.compareTo(b.targetHost);
    });
    if (hasMutation) {
      await _writeRecord(record);
    }
    return approvals;
  }

  Future<void> clear() async {
    await _storage.delete(key: _key);
  }

  String _buildRememberedApprovalKey({
    required String sessionOrigin,
    required String targetHost,
  }) {
    return '$sessionOrigin|$targetHost';
  }

  _RememberedApprovalKey? _parseRememberedApprovalKey(String rawKey) {
    final separator = rawKey.indexOf('|');
    if (separator <= 0 || separator >= rawKey.length - 1) {
      return null;
    }
    final sessionOrigin = normalizeNavigationSessionOrigin(
      rawKey.substring(0, separator),
    );
    final targetHost = normalizeSingleNavigationHost(
      rawKey.substring(separator + 1),
    );
    if (sessionOrigin.isEmpty || targetHost.isEmpty) {
      return null;
    }
    return _RememberedApprovalKey(
      sessionOrigin: sessionOrigin,
      targetHost: targetHost,
    );
  }

  Future<_NavigationPolicyRecord> _readRecord() async {
    final raw = await _storage.read(key: _key);
    if (raw == null || raw.trim().isEmpty) {
      return _NavigationPolicyRecord.empty();
    }
    final decoded = jsonDecode(raw);
    if (decoded is! Map) {
      return _NavigationPolicyRecord.empty();
    }

    final hostsRaw = decoded['allowedCrossOriginHosts'];
    final hosts = hostsRaw is List
        ? normalizeNavigationHostAllowList(
            hostsRaw.map((dynamic item) => item.toString()),
          )
        : <String>{};

    final remembered = <String, _StoredRememberedApproval>{};
    final rememberedRaw = decoded['rememberedApprovals'];
    if (rememberedRaw is Map) {
      for (final entry in rememberedRaw.entries) {
        final key = entry.key.toString().trim();
        if (key.isEmpty) {
          continue;
        }
        final parsed = _StoredRememberedApproval.tryParse(entry.value);
        if (parsed == null) {
          continue;
        }
        remembered[key] = parsed;
      }
    }
    return _NavigationPolicyRecord(
      allowedCrossOriginHosts: hosts,
      rememberedApprovals: remembered,
    );
  }

  Future<void> _writeRecord(_NavigationPolicyRecord record) async {
    if (record.allowedCrossOriginHosts.isEmpty &&
        record.rememberedApprovals.isEmpty) {
      await _storage.delete(key: _key);
      return;
    }

    final hosts = record.allowedCrossOriginHosts.toList()..sort();
    final rememberedPayload = <String, Map<String, dynamic>>{};
    for (final entry in record.rememberedApprovals.entries) {
      rememberedPayload[entry.key] = entry.value.toJson();
    }
    final payload = <String, dynamic>{
      'allowedCrossOriginHosts': hosts,
      'rememberedApprovals': rememberedPayload,
    };
    await _storage.write(key: _key, value: jsonEncode(payload));
  }

  static DateTime _defaultNowProvider() => DateTime.now().toUtc();
}

Set<String> parseNavigationHostAllowListInput(String text) {
  final parts = text.split(RegExp(r'[\s,;]+'));
  return normalizeNavigationHostAllowList(parts);
}

Set<String> normalizeNavigationHostAllowList(Iterable<String> rawHosts) {
  final normalized = <String>{};
  for (final item in rawHosts) {
    final host = normalizeSingleNavigationHost(item);
    if (host.isNotEmpty) {
      normalized.add(host);
    }
  }
  return normalized;
}

String normalizeSingleNavigationHost(String rawInput) {
  var raw = rawInput.trim().toLowerCase();
  if (raw.isEmpty) {
    return '';
  }
  if (raw.contains('://')) {
    final uri = Uri.tryParse(raw);
    if (uri == null || uri.host.trim().isEmpty) {
      return '';
    }
    raw = uri.host.toLowerCase();
  }
  if (raw.startsWith('.')) {
    raw = raw.substring(1);
  }
  if (raw.contains('/')) {
    raw = raw.split('/').first;
  }
  if (raw.contains(':')) {
    raw = raw.split(':').first;
  }
  if (raw.isEmpty) {
    return '';
  }
  final valid = RegExp(r'^[a-z0-9-]+(\.[a-z0-9-]+)*$').hasMatch(raw);
  if (!valid) {
    return '';
  }
  return raw;
}

String normalizeNavigationSessionOrigin(String rawInput) {
  final input = rawInput.trim();
  if (input.isEmpty) {
    return '';
  }
  final uri = Uri.tryParse(input);
  if (uri == null || !uri.hasScheme || uri.host.trim().isEmpty) {
    return '';
  }
  final scheme = uri.scheme.toLowerCase();
  if (scheme != 'http' && scheme != 'https') {
    return '';
  }
  final host = uri.host.toLowerCase();
  final hasDefaultPort =
      (scheme == 'https' && uri.port == 443) ||
      (scheme == 'http' && uri.port == 80);
  final portPart = uri.hasPort && !hasDefaultPort ? ':${uri.port}' : '';
  return '$scheme://$host$portPart';
}

class _NavigationPolicyRecord {
  _NavigationPolicyRecord({
    required this.allowedCrossOriginHosts,
    required this.rememberedApprovals,
  });

  Set<String> allowedCrossOriginHosts;
  final Map<String, _StoredRememberedApproval> rememberedApprovals;

  factory _NavigationPolicyRecord.empty() {
    return _NavigationPolicyRecord(
      allowedCrossOriginHosts: <String>{},
      rememberedApprovals: <String, _StoredRememberedApproval>{},
    );
  }
}

class _StoredRememberedApproval {
  const _StoredRememberedApproval({required this.expiresAtIso8601});

  final String expiresAtIso8601;

  DateTime? get expiresAtUtc {
    final parsed = DateTime.tryParse(expiresAtIso8601);
    if (parsed == null) {
      return null;
    }
    return parsed.toUtc();
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{'expiresAtIso8601': expiresAtIso8601};
  }

  static _StoredRememberedApproval? tryParse(dynamic input) {
    if (input is! Map) {
      return null;
    }
    final expiresAt = (input['expiresAtIso8601'] ?? '').toString().trim();
    if (expiresAt.isEmpty) {
      return null;
    }
    return _StoredRememberedApproval(expiresAtIso8601: expiresAt);
  }
}

class DappRememberedCrossOriginApproval {
  const DappRememberedCrossOriginApproval({
    required this.sessionOrigin,
    required this.targetHost,
    required this.expiresAtUtc,
  });

  final String sessionOrigin;
  final String targetHost;
  final DateTime expiresAtUtc;
}

class _RememberedApprovalKey {
  const _RememberedApprovalKey({
    required this.sessionOrigin,
    required this.targetHost,
  });

  final String sessionOrigin;
  final String targetHost;
}
