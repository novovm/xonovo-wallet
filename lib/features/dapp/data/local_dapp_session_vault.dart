import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../domain/dapp_session.dart';

class LocalDappSessionVault {
  LocalDappSessionVault({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const String _sessionsKey = 'wallet.dapp.sessions.v1';
  final FlutterSecureStorage _storage;

  Future<List<DappSession>> readSessions() async {
    final raw = await _storage.read(key: _sessionsKey);
    if (raw == null || raw.trim().isEmpty) {
      return <DappSession>[];
    }
    final decoded = jsonDecode(raw);
    if (decoded is! List<dynamic>) {
      return <DappSession>[];
    }
    final sessions = <DappSession>[];
    for (final item in decoded) {
      if (item is Map<String, dynamic>) {
        sessions.add(DappSession.fromJson(item));
      } else if (item is Map) {
        sessions.add(DappSession.fromJson(item.cast<String, dynamic>()));
      }
    }
    sessions.sort(
      (a, b) => b.connectedAtIso8601.compareTo(a.connectedAtIso8601),
    );
    return sessions;
  }

  Future<void> upsertSession(DappSession session) async {
    final normalizedOrigin = normalizeOrigin(session.origin);
    final sessions = await readSessions();
    final normalized = session.copyWith(origin: normalizedOrigin);
    final index = sessions.indexWhere((s) => s.origin == normalizedOrigin);
    if (index >= 0) {
      sessions[index] = normalized;
    } else {
      sessions.add(normalized);
    }
    await _writeSessions(sessions);
  }

  Future<void> removeSessionByOrigin(String origin) async {
    final normalizedOrigin = normalizeOrigin(origin);
    final sessions = await readSessions();
    sessions.removeWhere((session) => session.origin == normalizedOrigin);
    await _writeSessions(sessions);
  }

  Future<void> clear() async {
    await _storage.delete(key: _sessionsKey);
  }

  String normalizeOrigin(String rawInput) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('DApp URL 不能为空');
    }
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme || uri.host.trim().isEmpty) {
      throw const FormatException('请输入有效 URL，例如 https://app.example.com');
    }
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') {
      throw const FormatException('仅支持 http/https 协议');
    }
    final host = uri.host.toLowerCase();
    final hasDefaultPort =
        (scheme == 'https' && uri.port == 443) ||
        (scheme == 'http' && uri.port == 80);
    final portPart = uri.hasPort && !hasDefaultPort ? ':${uri.port}' : '';
    return '$scheme://$host$portPart';
  }

  Future<void> _writeSessions(List<DappSession> sessions) async {
    final payload = sessions.map((session) => session.toJson()).toList();
    await _storage.write(key: _sessionsKey, value: jsonEncode(payload));
  }
}
