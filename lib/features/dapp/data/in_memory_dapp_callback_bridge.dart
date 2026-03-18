import 'dart:async';

import '../domain/dapp_authorization_outcome.dart';
import '../domain/dapp_callback_bridge.dart';
import '../domain/dapp_callback_event.dart';

class InMemoryDappCallbackBridge implements DappCallbackBridge {
  InMemoryDappCallbackBridge({this.maxRetained = 50});

  final int maxRetained;
  final StreamController<DappCallbackEvent> _controller =
      StreamController<DappCallbackEvent>.broadcast();
  final List<DappCallbackEvent> _events = <DappCallbackEvent>[];

  @override
  List<DappCallbackEvent> readRecent({int limit = 20}) {
    if (limit <= 0 || _events.isEmpty) {
      return const <DappCallbackEvent>[];
    }
    final int actualLimit = limit > _events.length ? _events.length : limit;
    return List<DappCallbackEvent>.unmodifiable(_events.take(actualLimit));
  }

  @override
  Stream<DappCallbackEvent> watch() => _controller.stream;

  @override
  DappCallbackEvent dispatchAuthorizationOutcome(
    DappAuthorizationOutcome outcome,
  ) {
    final event = DappCallbackEvent(
      id: 'evt_${DateTime.now().microsecondsSinceEpoch}',
      origin: outcome.request.origin,
      topic: DappCallbackTopic.authorizationResolved,
      payload: outcome.toJson(),
      createdAtIso8601: DateTime.now().toUtc().toIso8601String(),
    );
    _events.insert(0, event);
    if (_events.length > maxRetained) {
      _events.removeRange(maxRetained, _events.length);
    }
    if (!_controller.isClosed) {
      _controller.add(event);
    }
    return event;
  }

  @override
  void clear() {
    _events.clear();
  }

  void dispose() {
    _controller.close();
  }
}
