import 'package:flutter_test/flutter_test.dart';
import 'package:xonovo_wallet/features/dapp/domain/dapp_bridge_capabilities.dart';
import 'package:xonovo_wallet/features/dapp/domain/dapp_bridge_event.dart';

void main() {
  test('capabilities fingerprint keeps stable key order', () {
    final left = buildCapabilitiesFingerprint(<String, dynamic>{
      'methods': <String>['connect', 'sign_message'],
      'permissions': <String, bool>{
        'sign_message': true,
        'send_transaction': false,
      },
    });
    final right = buildCapabilitiesFingerprint(<String, dynamic>{
      'permissions': <String, bool>{
        'send_transaction': false,
        'sign_message': true,
      },
      'methods': <String>['connect', 'sign_message'],
    });
    expect(left, right);
  });

  test('snapshot change emits accountChanged when address changed', () {
    final events = deriveBridgeEventsFromSnapshotChange(
      previousAddress: null,
      nextAddress: '0x1111111111111111111111111111111111111111',
      previousCapabilitiesFingerprint: '',
      nextCapabilitiesFingerprint: '',
      nextCapabilities: null,
    );
    expect(events.length, 1);
    expect(events.first.name, DappBridgeEventName.accountChanged);
    expect(
      events.first.payload['address'],
      '0x1111111111111111111111111111111111111111',
    );
  });

  test(
    'snapshot change emits capabilitiesChanged when fingerprint changed',
    () {
      final events = deriveBridgeEventsFromSnapshotChange(
        previousAddress: '0x1111111111111111111111111111111111111111',
        nextAddress: '0x1111111111111111111111111111111111111111',
        previousCapabilitiesFingerprint: '',
        nextCapabilitiesFingerprint: '{"methods":["connect"]}',
        nextCapabilities: <String, dynamic>{
          'methods': <String>['connect'],
        },
      );
      expect(events.length, 1);
      expect(events.first.name, DappBridgeEventName.capabilitiesChanged);
      expect(events.first.payload['methods'], <String>['connect']);
    },
  );

  test('wallet ready event includes url and bridge version', () {
    final event = buildWalletReadyBridgeEvent(
      currentUrl: 'https://app.example.com',
      bridgeVersion: DappBridgeCapabilities.bridgeVersion,
    );
    expect(event.name, DappBridgeEventName.walletReady);
    expect(event.payload['url'], 'https://app.example.com');
    expect(
      event.payload['bridgeVersion'],
      DappBridgeCapabilities.bridgeVersion,
    );
  });

  test('connect success emits accountChanged when address exists', () {
    final events = deriveBridgeEventsFromSuccess(
      method: 'connect',
      result: <String, dynamic>{
        'origin': 'https://app.example.com',
        'address': '0x1111111111111111111111111111111111111111',
      },
    );
    expect(events.length, 1);
    expect(events.first.name, DappBridgeEventName.accountChanged);
    expect(
      events.first.payload['address'],
      '0x1111111111111111111111111111111111111111',
    );
  });

  test('get_capabilities success emits capabilitiesChanged', () {
    final events = deriveBridgeEventsFromSuccess(
      method: 'get_capabilities',
      result: <String, dynamic>{
        'methods': <String>['connect'],
      },
    );
    expect(events.length, 1);
    expect(events.first.name, DappBridgeEventName.capabilitiesChanged);
    expect(events.first.payload['methods'], <String>['connect']);
  });

  test('send_transaction success emits chainChanged from request payload', () {
    final events = deriveBridgeEventsFromSuccess(
      method: 'send_transaction',
      result: <String, dynamic>{
        'request': <String, dynamic>{'domain': 'evm_plugin', 'chain': '1'},
      },
    );
    expect(events.length, 1);
    expect(events.first.name, DappBridgeEventName.chainChanged);
    expect(events.first.payload['domain'], 'evm_plugin');
    expect(events.first.payload['chain'], '1');
  });
}
