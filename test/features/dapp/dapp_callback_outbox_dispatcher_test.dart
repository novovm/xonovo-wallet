import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xonovo_wallet/features/dapp/data/dapp_callback_outbox_dispatcher.dart';
import 'package:xonovo_wallet/features/dapp/data/in_memory_dapp_callback_connector.dart';
import 'package:xonovo_wallet/features/dapp/data/local_dapp_callback_outbox_vault.dart';
import 'package:xonovo_wallet/features/dapp/domain/dapp_callback_event.dart';

void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
  });

  DappCallbackEvent buildEvent({
    required String id,
    required String origin,
    required String decision,
  }) {
    return DappCallbackEvent(
      id: id,
      origin: origin,
      topic: DappCallbackTopic.authorizationResolved,
      payload: <String, dynamic>{
        'requestType': 'sign_message',
        'decision': decision,
      },
      createdAtIso8601: DateTime.now().toUtc().toIso8601String(),
    );
  }

  test(
    'dispatchPending delivers pending events and marks them delivered',
    () async {
      final vault = LocalDappCallbackOutboxVault();
      await vault.enqueueEvent(
        buildEvent(
          id: 'evt_1',
          origin: 'https://a.example.com',
          decision: '已同意',
        ),
      );
      await vault.enqueueEvent(
        buildEvent(
          id: 'evt_2',
          origin: 'https://b.example.com',
          decision: '已拒绝',
        ),
      );
      final connector = InMemoryDappCallbackConnector(
        channelName: 'test_connector',
      );
      final dispatcher = DappCallbackOutboxDispatcher(
        outboxVault: vault,
        connector: connector,
      );

      final report = await dispatcher.dispatchPending(limit: 10);

      expect(report.connector, 'test_connector');
      expect(report.attempted, 2);
      expect(report.delivered, 2);
      expect(report.failed, 0);
      expect(report.deadLettered, 0);
      expect(connector.deliveredEvents.length, 2);
      expect(await vault.readPending(limit: 10), isEmpty);
    },
  );

  test('dispatchPending keeps failed events as pending', () async {
    final vault = LocalDappCallbackOutboxVault();
    await vault.enqueueEvent(
      buildEvent(
        id: 'evt_ok',
        origin: 'https://ok.example.com',
        decision: '已同意',
      ),
    );
    await vault.enqueueEvent(
      buildEvent(
        id: 'evt_fail',
        origin: 'https://fail.example.com',
        decision: '已同意',
      ),
    );
    final connector = InMemoryDappCallbackConnector(
      channelName: 'flaky_connector',
      shouldFail: (event) => event.origin.contains('fail'),
    );
    final dispatcher = DappCallbackOutboxDispatcher(
      outboxVault: vault,
      connector: connector,
    );

    final report = await dispatcher.dispatchPending(limit: 10);

    expect(report.attempted, 2);
    expect(report.delivered, 1);
    expect(report.failed, 1);
    expect(report.deadLettered, 0);
    expect(report.failedEventIds, contains('evt_fail'));
    final pending = await vault.readPending(limit: 10);
    expect(pending.length, 1);
    expect(pending.first.event.id, 'evt_fail');
    expect(pending.first.retryCount, 1);
    expect(await vault.readDeadLetters(limit: 10), isEmpty);
  });

  test(
    'dispatchPending moves event to dead letter after retry threshold',
    () async {
      final vault = LocalDappCallbackOutboxVault();
      await vault.enqueueEvent(
        buildEvent(
          id: 'evt_dead',
          origin: 'https://dead.example.com',
          decision: '已同意',
        ),
      );
      final connector = InMemoryDappCallbackConnector(
        channelName: 'always_fail_connector',
        shouldFail: (_) => true,
      );
      final dispatcher = DappCallbackOutboxDispatcher(
        outboxVault: vault,
        connector: connector,
        maxRetryBeforeDeadLetter: 1,
      );

      final report = await dispatcher.dispatchPending(limit: 10);

      expect(report.attempted, 1);
      expect(report.delivered, 0);
      expect(report.failed, 1);
      expect(report.deadLettered, 1);
      expect(report.deadLetteredEventIds, contains('evt_dead'));
      expect(await vault.readPending(limit: 10), isEmpty);
      final dead = await vault.readDeadLetters(limit: 10);
      expect(dead.length, 1);
      expect(dead.first.event.id, 'evt_dead');
      expect(dead.first.deadLettered, isTrue);
    },
  );
}
