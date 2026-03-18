import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xonovo_wallet/features/dapp/data/method_channel_dapp_callback_connector.dart';
import 'package:xonovo_wallet/features/dapp/domain/dapp_callback_event.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MethodChannel channel = MethodChannel(
    'com.xonovo.wallet/dapp_callback',
  );
  final TestDefaultBinaryMessenger messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  DappCallbackEvent buildEvent() {
    return DappCallbackEvent(
      id: 'evt_test_1',
      origin: 'https://dapp.example.com',
      topic: DappCallbackTopic.authorizationResolved,
      payload: const <String, dynamic>{
        'requestType': 'sign_message',
        'decision': '已同意',
      },
      createdAtIso8601: DateTime.utc(2026, 3, 18).toIso8601String(),
    );
  }

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('deliver parses success response', () async {
    messenger.setMockMethodCallHandler(channel, (MethodCall call) async {
      expect(call.method, 'deliverCallbackEvent');
      final args = call.arguments as Map<dynamic, dynamic>;
      final event = args['event'] as Map<dynamic, dynamic>;
      expect(event['id'], 'evt_test_1');
      return <String, dynamic>{
        'delivered': true,
        'externalId': 'native_evt_1',
        'message': 'ok',
      };
    });
    final connector = MethodChannelDappCallbackConnector(
      channelName: 'method_channel_connector',
    );

    final ack = await connector.deliver(buildEvent());

    expect(ack.delivered, isTrue);
    expect(ack.externalId, 'native_evt_1');
    expect(ack.message, 'ok');
  });

  test('deliver handles invalid response map', () async {
    messenger.setMockMethodCallHandler(channel, (MethodCall call) async {
      return 'bad_payload';
    });
    final connector = MethodChannelDappCallbackConnector();

    final ack = await connector.deliver(buildEvent());

    expect(ack.delivered, isFalse);
    expect(ack.message, 'invalid method channel response');
  });

  test('deliver maps PlatformException to failed ack', () async {
    messenger.setMockMethodCallHandler(channel, (MethodCall call) async {
      throw PlatformException(
        code: 'native_unavailable',
        message: 'bridge down',
      );
    });
    final connector = MethodChannelDappCallbackConnector();

    final ack = await connector.deliver(buildEvent());

    expect(ack.delivered, isFalse);
    expect(ack.message, 'bridge down');
  });

  test('deliver maps generic exception to failed ack', () async {
    messenger.setMockMethodCallHandler(channel, (MethodCall call) async {
      throw StateError('boom');
    });
    final connector = MethodChannelDappCallbackConnector();

    final ack = await connector.deliver(buildEvent());

    expect(ack.delivered, isFalse);
    expect(ack.message, contains('boom'));
  });
}
