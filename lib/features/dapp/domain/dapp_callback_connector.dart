import 'dapp_callback_event.dart';

class DappCallbackDeliveryAck {
  const DappCallbackDeliveryAck({
    required this.delivered,
    this.externalId,
    this.message,
  });

  final bool delivered;
  final String? externalId;
  final String? message;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'delivered': delivered,
      if (externalId != null) 'externalId': externalId,
      if (message != null) 'message': message,
    };
  }
}

abstract class DappCallbackConnector {
  String get channelName;

  Future<DappCallbackDeliveryAck> deliver(DappCallbackEvent event);
}
