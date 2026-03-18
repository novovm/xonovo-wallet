import 'package:flutter/services.dart';

import '../domain/dapp_callback_connector.dart';
import '../domain/dapp_callback_event.dart';

class MethodChannelDappCallbackConnector implements DappCallbackConnector {
  MethodChannelDappCallbackConnector({
    MethodChannel? channel,
    this.channelName = 'method_channel_connector',
  }) : _channel = channel ?? const MethodChannel(_defaultChannelName);

  static const String _defaultChannelName = 'com.xonovo.wallet/dapp_callback';
  static const String _deliverMethod = 'deliverCallbackEvent';

  final MethodChannel _channel;

  @override
  final String channelName;

  @override
  Future<DappCallbackDeliveryAck> deliver(DappCallbackEvent event) async {
    try {
      final raw = await _channel.invokeMethod<dynamic>(
        _deliverMethod,
        <String, dynamic>{'event': event.toJson()},
      );
      if (raw is Map) {
        final map = raw.cast<String, dynamic>();
        return DappCallbackDeliveryAck(
          delivered: map['delivered'] as bool? ?? false,
          externalId: (map['externalId'] as String?)?.trim(),
          message: (map['message'] as String?)?.trim(),
        );
      }
      return const DappCallbackDeliveryAck(
        delivered: false,
        message: 'invalid method channel response',
      );
    } on PlatformException catch (e) {
      return DappCallbackDeliveryAck(
        delivered: false,
        message: e.message ?? e.code,
      );
    } catch (e) {
      return DappCallbackDeliveryAck(delivered: false, message: e.toString());
    }
  }
}
