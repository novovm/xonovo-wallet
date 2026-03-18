import 'package:flutter_test/flutter_test.dart';
import 'package:xonovo_wallet/features/dapp/data/in_memory_dapp_callback_bridge.dart';
import 'package:xonovo_wallet/features/dapp/domain/dapp_authorization.dart';
import 'package:xonovo_wallet/features/dapp/domain/dapp_authorization_outcome.dart';

void main() {
  DappAuthorizationOutcome buildOutcome({
    required String origin,
    required bool approved,
  }) {
    return DappAuthorizationOutcome(
      timeIso8601: DateTime.now().toUtc().toIso8601String(),
      request: DappAuthorizationRequest(
        origin: origin,
        type: DappAuthorizationType.signMessage,
        message: 'hello',
      ),
      dapp: origin,
      approved: approved,
      policyApplied: false,
      execution: <String, dynamic>{'status': approved ? 'signed' : 'failed'},
    );
  }

  test('dispatch emits callback event and keeps latest records', () async {
    final bridge = InMemoryDappCallbackBridge(maxRetained: 2);
    final received = <String>[];
    final sub = bridge.watch().listen((event) {
      received.add(event.topic.label);
    });

    bridge.dispatchAuthorizationOutcome(
      buildOutcome(origin: 'https://a.example.com', approved: true),
    );
    bridge.dispatchAuthorizationOutcome(
      buildOutcome(origin: 'https://b.example.com', approved: false),
    );
    bridge.dispatchAuthorizationOutcome(
      buildOutcome(origin: 'https://c.example.com', approved: true),
    );
    await Future<void>.delayed(Duration.zero);

    expect(received.length, 3);
    final recent = bridge.readRecent(limit: 10);
    expect(recent.length, 2);
    expect(recent.first.origin, 'https://c.example.com');
    expect(recent.first.payload['decision'], '已同意');
    expect(recent[1].origin, 'https://b.example.com');

    await sub.cancel();
    bridge.dispose();
  });

  test('clear removes all cached callback events', () {
    final bridge = InMemoryDappCallbackBridge();
    bridge.dispatchAuthorizationOutcome(
      buildOutcome(origin: 'https://x.example.com', approved: true),
    );

    expect(bridge.readRecent().isNotEmpty, isTrue);
    bridge.clear();
    expect(bridge.readRecent(), isEmpty);

    bridge.dispose();
  });
}
