import 'dapp_authorization_outcome.dart';
import 'dapp_callback_event.dart';

abstract class DappCallbackBridge {
  List<DappCallbackEvent> readRecent({int limit = 20});

  Stream<DappCallbackEvent> watch();

  DappCallbackEvent dispatchAuthorizationOutcome(
    DappAuthorizationOutcome outcome,
  );

  void clear();
}
