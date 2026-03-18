import 'dart:collection';
import 'dart:convert';

class DappBridgeEventName {
  static const String walletReady = 'walletReady';
  static const String accountChanged = 'accountChanged';
  static const String chainChanged = 'chainChanged';
  static const String capabilitiesChanged = 'capabilitiesChanged';
  static const String walletError = 'walletError';
}

class DappBridgeEvent {
  const DappBridgeEvent({required this.name, required this.payload});

  final String name;
  final Map<String, dynamic> payload;
}

String buildCapabilitiesFingerprint(Map<String, dynamic>? capabilities) {
  if (capabilities == null) {
    return '';
  }
  return jsonEncode(_canonicalizeForJson(capabilities));
}

List<DappBridgeEvent> deriveBridgeEventsFromSnapshotChange({
  required String? previousAddress,
  required String? nextAddress,
  required String previousCapabilitiesFingerprint,
  required String nextCapabilitiesFingerprint,
  required Map<String, dynamic>? nextCapabilities,
}) {
  final events = <DappBridgeEvent>[];
  if ((previousAddress ?? '') != (nextAddress ?? '')) {
    events.add(
      DappBridgeEvent(
        name: DappBridgeEventName.accountChanged,
        payload: <String, dynamic>{'address': nextAddress},
      ),
    );
  }
  if (previousCapabilitiesFingerprint != nextCapabilitiesFingerprint) {
    events.add(
      DappBridgeEvent(
        name: DappBridgeEventName.capabilitiesChanged,
        payload: nextCapabilities ?? const <String, dynamic>{},
      ),
    );
  }
  return events;
}

DappBridgeEvent buildWalletReadyBridgeEvent({
  required String currentUrl,
  required String bridgeVersion,
}) {
  return DappBridgeEvent(
    name: DappBridgeEventName.walletReady,
    payload: <String, dynamic>{
      'url': currentUrl,
      'bridgeVersion': bridgeVersion,
    },
  );
}

List<DappBridgeEvent> deriveBridgeEventsFromSuccess({
  required String method,
  required dynamic result,
}) {
  final events = <DappBridgeEvent>[];
  final normalized = method.trim().toLowerCase();
  final resultMap = _asStringKeyMap(result);
  if (normalized == 'connect') {
    final address = _readText(resultMap, 'address');
    if (address.isNotEmpty) {
      events.add(
        DappBridgeEvent(
          name: DappBridgeEventName.accountChanged,
          payload: <String, dynamic>{
            'address': address,
            if (resultMap != null) 'origin': _readText(resultMap, 'origin'),
          },
        ),
      );
    }
    return events;
  }

  if (normalized == 'get_capabilities') {
    events.add(
      DappBridgeEvent(
        name: DappBridgeEventName.capabilitiesChanged,
        payload: resultMap ?? const <String, dynamic>{},
      ),
    );
    return events;
  }

  if (normalized == 'send_transaction') {
    final requestMap = _asStringKeyMap(resultMap?['request']);
    final chain = _readText(requestMap, 'chain').isNotEmpty
        ? _readText(requestMap, 'chain')
        : _readText(resultMap, 'chain');
    final domain = _readText(requestMap, 'domain').isNotEmpty
        ? _readText(requestMap, 'domain')
        : _readText(resultMap, 'domain');
    if (chain.isNotEmpty || domain.isNotEmpty) {
      events.add(
        DappBridgeEvent(
          name: DappBridgeEventName.chainChanged,
          payload: <String, dynamic>{
            if (chain.isNotEmpty) 'chain': chain,
            if (domain.isNotEmpty) 'domain': domain,
          },
        ),
      );
    }
  }
  return events;
}

Map<String, dynamic>? _asStringKeyMap(dynamic value) {
  if (value is Map) {
    return Map<String, dynamic>.from(value);
  }
  return null;
}

String _readText(Map<String, dynamic>? map, String key) {
  if (map == null) {
    return '';
  }
  return (map[key] ?? '').toString().trim();
}

dynamic _canonicalizeForJson(dynamic value) {
  if (value is Map) {
    final sorted = SplayTreeMap<String, dynamic>();
    value.forEach((dynamic key, dynamic nested) {
      sorted[key.toString()] = _canonicalizeForJson(nested);
    });
    return sorted;
  }
  if (value is List) {
    return value.map(_canonicalizeForJson).toList(growable: false);
  }
  return value;
}
