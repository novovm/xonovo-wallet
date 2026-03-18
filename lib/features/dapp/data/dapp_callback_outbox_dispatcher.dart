import '../domain/dapp_callback_connector.dart';
import '../domain/dapp_callback_outbox_item.dart';
import 'local_dapp_callback_outbox_vault.dart';

class DappCallbackDispatchReport {
  const DappCallbackDispatchReport({
    required this.connector,
    required this.attempted,
    required this.delivered,
    required this.failed,
    required this.deadLettered,
    required this.deliveredEventIds,
    required this.failedEventIds,
    required this.deadLetteredEventIds,
    this.lastFailureMessage,
  });

  final String connector;
  final int attempted;
  final int delivered;
  final int failed;
  final int deadLettered;
  final List<String> deliveredEventIds;
  final List<String> failedEventIds;
  final List<String> deadLetteredEventIds;
  final String? lastFailureMessage;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'connector': connector,
      'attempted': attempted,
      'delivered': delivered,
      'failed': failed,
      'deadLettered': deadLettered,
      'deliveredEventIds': deliveredEventIds,
      'failedEventIds': failedEventIds,
      'deadLetteredEventIds': deadLetteredEventIds,
      if (lastFailureMessage != null) 'lastFailureMessage': lastFailureMessage,
    };
  }
}

class DappCallbackOutboxDispatcher {
  const DappCallbackOutboxDispatcher({
    required this.outboxVault,
    required this.connector,
    this.maxRetryBeforeDeadLetter = 3,
  });

  final LocalDappCallbackOutboxVault outboxVault;
  final DappCallbackConnector connector;
  final int maxRetryBeforeDeadLetter;

  Future<DappCallbackDispatchReport> dispatchPending({
    String? origin,
    int limit = 20,
  }) async {
    final pending = await outboxVault.readPending(origin: origin, limit: limit);
    if (pending.isEmpty) {
      return DappCallbackDispatchReport(
        connector: connector.channelName,
        attempted: 0,
        delivered: 0,
        failed: 0,
        deadLettered: 0,
        deliveredEventIds: const <String>[],
        failedEventIds: const <String>[],
        deadLetteredEventIds: const <String>[],
      );
    }

    var delivered = 0;
    var failed = 0;
    var deadLettered = 0;
    final deliveredIds = <String>[];
    final failedIds = <String>[];
    final deadLetteredIds = <String>[];
    String? lastFailureMessage;

    for (final item in pending) {
      final event = item.event;
      final result = await _deliverOne(item);
      if (result.delivered) {
        delivered += 1;
        deliveredIds.add(event.id);
      } else {
        failed += 1;
        failedIds.add(event.id);
        if (result.deadLettered) {
          deadLettered += 1;
          deadLetteredIds.add(event.id);
        }
        lastFailureMessage = result.failureMessage;
      }
    }

    return DappCallbackDispatchReport(
      connector: connector.channelName,
      attempted: pending.length,
      delivered: delivered,
      failed: failed,
      deadLettered: deadLettered,
      deliveredEventIds: deliveredIds,
      failedEventIds: failedIds,
      deadLetteredEventIds: deadLetteredIds,
      lastFailureMessage: lastFailureMessage,
    );
  }

  Future<({bool delivered, bool deadLettered, String? failureMessage})>
  _deliverOne(DappCallbackOutboxItem item) async {
    final event = item.event;
    String failureMessage = 'event ${event.id} delivery failed';
    bool deadLettered = false;
    try {
      final ack = await connector.deliver(event);
      if (!ack.delivered) {
        final nextRetry = item.retryCount + 1;
        deadLettered = nextRetry >= maxRetryBeforeDeadLetter;
        failureMessage = ack.message ?? failureMessage;
        await outboxVault.markDeliveryFailed(
          event.id,
          error: failureMessage,
          deadLetter: deadLettered,
        );
        return (
          delivered: false,
          deadLettered: deadLettered,
          failureMessage: failureMessage,
        );
      }
      await outboxVault.markDelivered(event.id);
      return (delivered: true, deadLettered: false, failureMessage: null);
    } catch (e) {
      final nextRetry = item.retryCount + 1;
      deadLettered = nextRetry >= maxRetryBeforeDeadLetter;
      failureMessage = e.toString();
      await outboxVault.markDeliveryFailed(
        event.id,
        error: failureMessage,
        deadLetter: deadLettered,
      );
      return (
        delivered: false,
        deadLettered: deadLettered,
        failureMessage: failureMessage,
      );
    }
  }
}
