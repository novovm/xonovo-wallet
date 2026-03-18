import 'package:flutter_test/flutter_test.dart';
import 'package:xonovo_wallet/features/dapp/domain/dapp_bridge_capabilities.dart';
import 'package:xonovo_wallet/features/dapp/domain/dapp_bridge_error.dart';

void main() {
  test('capabilities include required protocol fields', () {
    final caps = buildDappBridgeCapabilities(
      allowSignMessage: true,
      allowSendTransaction: false,
    );
    expect(caps['protocol'], DappBridgeCapabilities.protocol);
    expect(caps['bridgeVersion'], DappBridgeCapabilities.bridgeVersion);
    expect(caps['methods'], contains('get_capabilities'));
    expect(caps['methods'], contains('send_transaction'));
    expect(caps['errors'], contains(DappBridgeErrorCode.userRejected));
  });

  test('capabilities reflect session permissions', () {
    final caps = buildDappBridgeCapabilities(
      allowSignMessage: false,
      allowSendTransaction: true,
    );
    final permissions = caps['permissions'] as Map<String, dynamic>;
    expect(permissions['sign_message'], isFalse);
    expect(permissions['send_transaction'], isTrue);
  });
}
