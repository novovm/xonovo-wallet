import '../domain/dapp_callback_connector.dart';
import '../domain/dapp_callback_event.dart';

class InMemoryDappCallbackConnector implements DappCallbackConnector {
  InMemoryDappCallbackConnector({
    this.channelName = 'in_memory_connector',
    this.shouldFail,
  });

  @override
  final String channelName;

  final bool Function(DappCallbackEvent event)? shouldFail;
  final List<DappCallbackEvent> deliveredEvents = <DappCallbackEvent>[];

  @override
  Future<DappCallbackDeliveryAck> deliver(DappCallbackEvent event) async {
    if (shouldFail?.call(event) ?? false) {
      return const DappCallbackDeliveryAck(
        delivered: false,
        message: 'connector rejected event',
      );
    }
    deliveredEvents.insert(0, event);
    return DappCallbackDeliveryAck(
      delivered: true,
      externalId: 'mem_${event.id}',
      message: 'delivered',
    );
  }
}
