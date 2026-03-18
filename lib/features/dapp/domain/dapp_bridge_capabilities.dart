import 'dapp_bridge_error.dart';

class DappBridgeCapabilities {
  static const String protocol = 'xonovo_wallet_bridge';
  static const String bridgeVersion = 'mvp-1';

  static const List<String> supportedMethods = <String>[
    'connect',
    'get_capabilities',
    'sign_message',
    'send_transaction',
  ];

  static const List<String> supportedErrorCodes = <String>[
    DappBridgeErrorCode.invalidOrigin,
    DappBridgeErrorCode.sessionNotFound,
    DappBridgeErrorCode.unsupportedMethod,
    DappBridgeErrorCode.invalidParams,
    DappBridgeErrorCode.permissionDenied,
    DappBridgeErrorCode.authFlowAborted,
    DappBridgeErrorCode.userRejected,
    DappBridgeErrorCode.executionFailed,
    DappBridgeErrorCode.bridgeInvalidPayload,
    DappBridgeErrorCode.bridgeHandlerException,
    DappBridgeErrorCode.unknownError,
  ];
}

Map<String, dynamic> buildDappBridgeCapabilities({
  required bool allowSignMessage,
  required bool allowSendTransaction,
}) {
  return <String, dynamic>{
    'protocol': DappBridgeCapabilities.protocol,
    'bridgeVersion': DappBridgeCapabilities.bridgeVersion,
    'methods': DappBridgeCapabilities.supportedMethods,
    'errors': DappBridgeCapabilities.supportedErrorCodes,
    'permissions': <String, bool>{
      'sign_message': allowSignMessage,
      'send_transaction': allowSendTransaction,
    },
  };
}
