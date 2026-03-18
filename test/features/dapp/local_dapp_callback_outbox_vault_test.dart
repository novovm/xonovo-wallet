import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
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

  test('enqueue + read pending + mark delivered', () async {
    final vault = LocalDappCallbackOutboxVault();
    await vault.enqueueEvent(
      buildEvent(id: 'evt_1', origin: 'https://a.example.com', decision: '已同意'),
    );
    await vault.enqueueEvent(
      buildEvent(id: 'evt_2', origin: 'https://b.example.com', decision: '已拒绝'),
    );

    var pending = await vault.readPending(limit: 10);
    expect(pending.length, 2);
    expect(pending.first.event.id, 'evt_2');

    pending = await vault.readPending(
      origin: 'https://a.example.com',
      limit: 10,
    );
    expect(pending.length, 1);
    expect(pending.first.event.id, 'evt_1');

    await vault.markDelivered('evt_1');
    pending = await vault.readPending(
      origin: 'https://a.example.com',
      limit: 10,
    );
    expect(pending, isEmpty);

    final items = await vault.readItems();
    expect(items.length, 2);
    expect(items.where((item) => item.delivered).length, 1);
  });

  test('clear removes all outbox items', () async {
    final vault = LocalDappCallbackOutboxVault();
    await vault.enqueueEvent(
      buildEvent(id: 'evt_3', origin: 'https://c.example.com', decision: '已同意'),
    );
    expect((await vault.readItems()).isNotEmpty, isTrue);
    await vault.clear();
    expect(await vault.readItems(), isEmpty);
  });

  test(
    'markDeliveryFailed increases retry and can move item to dead letter',
    () async {
      final vault = LocalDappCallbackOutboxVault();
      await vault.enqueueEvent(
        buildEvent(
          id: 'evt_fail',
          origin: 'https://fail.example.com',
          decision: '已同意',
        ),
      );

      await vault.markDeliveryFailed(
        'evt_fail',
        error: 'timeout',
        deadLetter: false,
      );
      var pending = await vault.readPending(limit: 10);
      expect(pending.length, 1);
      expect(pending.first.retryCount, 1);
      expect(pending.first.lastError, 'timeout');
      expect(pending.first.deadLettered, isFalse);

      await vault.markDeliveryFailed(
        'evt_fail',
        error: 'retry exhausted',
        deadLetter: true,
      );
      pending = await vault.readPending(limit: 10);
      expect(pending, isEmpty);

      final deadLetters = await vault.readDeadLetters(limit: 10);
      expect(deadLetters.length, 1);
      expect(deadLetters.first.event.id, 'evt_fail');
      expect(deadLetters.first.retryCount, 2);
      expect(deadLetters.first.deadLettered, isTrue);
    },
  );
}
