import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../domain/dapp_callback_event.dart';
import '../domain/dapp_callback_outbox_item.dart';

class LocalDappCallbackOutboxVault {
  LocalDappCallbackOutboxVault({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const String _outboxKey = 'wallet.dapp.callback.outbox.v1';
  final FlutterSecureStorage _storage;

  Future<List<DappCallbackOutboxItem>> readItems() async {
    final raw = await _storage.read(key: _outboxKey);
    if (raw == null || raw.trim().isEmpty) {
      return <DappCallbackOutboxItem>[];
    }
    final decoded = jsonDecode(raw);
    if (decoded is! List<dynamic>) {
      return <DappCallbackOutboxItem>[];
    }
    final items = <DappCallbackOutboxItem>[];
    for (final item in decoded) {
      if (item is Map<String, dynamic>) {
        items.add(DappCallbackOutboxItem.fromJson(item));
      } else if (item is Map) {
        items.add(
          DappCallbackOutboxItem.fromJson(item.cast<String, dynamic>()),
        );
      }
    }
    items.sort(
      (a, b) => b.event.createdAtIso8601.compareTo(a.event.createdAtIso8601),
    );
    return items;
  }

  Future<List<DappCallbackOutboxItem>> readPending({
    String? origin,
    int limit = 20,
  }) async {
    if (limit <= 0) {
      return const <DappCallbackOutboxItem>[];
    }
    final all = await readItems();
    final pending = all
        .where((item) {
          if (item.delivered || item.deadLettered) {
            return false;
          }
          if (origin == null || origin.trim().isEmpty) {
            return true;
          }
          return item.event.origin == origin.trim();
        })
        .toList(growable: false);
    if (pending.length <= limit) {
      return pending;
    }
    return pending.take(limit).toList(growable: false);
  }

  Future<List<DappCallbackOutboxItem>> readDeadLetters({
    String? origin,
    int limit = 20,
  }) async {
    if (limit <= 0) {
      return const <DappCallbackOutboxItem>[];
    }
    final all = await readItems();
    final deadLetters = all
        .where((item) {
          if (!item.deadLettered) {
            return false;
          }
          if (origin == null || origin.trim().isEmpty) {
            return true;
          }
          return item.event.origin == origin.trim();
        })
        .toList(growable: false);
    if (deadLetters.length <= limit) {
      return deadLetters;
    }
    return deadLetters.take(limit).toList(growable: false);
  }

  Future<void> enqueueEvent(DappCallbackEvent event) async {
    final items = await readItems();
    items.removeWhere((item) => item.event.id == event.id);
    items.insert(
      0,
      DappCallbackOutboxItem(
        event: event,
        delivered: false,
        retryCount: 0,
        deadLettered: false,
      ),
    );
    await _writeItems(items);
  }

  Future<void> markDelivered(String eventId) async {
    final normalized = eventId.trim();
    if (normalized.isEmpty) {
      return;
    }
    final items = await readItems();
    var changed = false;
    final now = DateTime.now().toUtc().toIso8601String();
    final updated = items
        .map((item) {
          if (item.event.id != normalized || item.delivered) {
            return item;
          }
          changed = true;
          return DappCallbackOutboxItem(
            event: item.event,
            delivered: true,
            deliveredAtIso8601: now,
            retryCount: item.retryCount,
            lastAttemptAtIso8601: now,
            deadLettered: item.deadLettered,
            deadLetteredAtIso8601: item.deadLetteredAtIso8601,
          );
        })
        .toList(growable: false);
    if (changed) {
      await _writeItems(updated);
    }
  }

  Future<void> markDeliveryFailed(
    String eventId, {
    String? error,
    bool deadLetter = false,
  }) async {
    final normalized = eventId.trim();
    if (normalized.isEmpty) {
      return;
    }
    final items = await readItems();
    var changed = false;
    final now = DateTime.now().toUtc().toIso8601String();
    final updated = items
        .map((item) {
          if (item.event.id != normalized || item.delivered) {
            return item;
          }
          changed = true;
          return DappCallbackOutboxItem(
            event: item.event,
            delivered: false,
            retryCount: item.retryCount + 1,
            lastAttemptAtIso8601: now,
            lastError: (error ?? '').trim().isEmpty ? item.lastError : error,
            deadLettered: deadLetter,
            deadLetteredAtIso8601: deadLetter
                ? now
                : item.deadLetteredAtIso8601,
          );
        })
        .toList(growable: false);
    if (changed) {
      await _writeItems(updated);
    }
  }

  Future<void> clear() async {
    await _storage.delete(key: _outboxKey);
  }

  Future<void> _writeItems(List<DappCallbackOutboxItem> items) async {
    final payload = items.map((item) => item.toJson()).toList(growable: false);
    await _storage.write(key: _outboxKey, value: jsonEncode(payload));
  }
}
