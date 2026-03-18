import '../../../core/i18n/app_localizations.dart';

class DappBridgeErrorCode {
  static const String invalidOrigin = 'INVALID_ORIGIN';
  static const String sessionNotFound = 'SESSION_NOT_FOUND';
  static const String unsupportedMethod = 'UNSUPPORTED_METHOD';
  static const String invalidParams = 'INVALID_PARAMS';
  static const String permissionDenied = 'PERMISSION_DENIED';
  static const String authFlowAborted = 'AUTH_FLOW_ABORTED';
  static const String userRejected = 'USER_REJECTED';
  static const String executionFailed = 'EXECUTION_FAILED';
  static const String bridgeInvalidPayload = 'BRIDGE_INVALID_PAYLOAD';
  static const String bridgeHandlerException = 'BRIDGE_HANDLER_EXCEPTION';
  static const String unknownError = 'UNKNOWN_ERROR';
}

enum DappBridgeUiHandling { silent, notify }

class DappBridgeErrorUiHint {
  const DappBridgeErrorUiHint({
    required this.title,
    required this.suggestion,
    required this.handling,
  });

  final String title;
  final String suggestion;
  final DappBridgeUiHandling handling;
}

String _s(AppStrings? appStrings, String key, String zhFallback) {
  if (appStrings == null) {
    return zhFallback;
  }
  return appStrings.t(key);
}

DappBridgeErrorUiHint resolveDappBridgeErrorUiHint(
  String? code, {
  AppStrings? appStrings,
}) {
  switch ((code ?? '').trim().toUpperCase()) {
    case DappBridgeErrorCode.userRejected:
      return DappBridgeErrorUiHint(
        title: _s(appStrings, 'dapp_bridge_err_user_rejected', '用户已拒绝'),
        suggestion: _s(
          appStrings,
          'dapp_bridge_err_user_rejected_suggestion',
          '无需报错弹窗，保持当前页面状态即可。',
        ),
        handling: DappBridgeUiHandling.silent,
      );
    case DappBridgeErrorCode.invalidParams:
      return DappBridgeErrorUiHint(
        title: _s(appStrings, 'dapp_bridge_err_invalid_params', '请求参数错误'),
        suggestion: _s(
          appStrings,
          'dapp_bridge_err_invalid_params_suggestion',
          '请检查 DApp 请求参数格式后重试。',
        ),
        handling: DappBridgeUiHandling.notify,
      );
    case DappBridgeErrorCode.sessionNotFound:
      return DappBridgeErrorUiHint(
        title: _s(appStrings, 'dapp_bridge_err_session_not_found', '会话不存在'),
        suggestion: _s(
          appStrings,
          'dapp_bridge_err_session_not_found_suggestion',
          '请先在 DApp Hub 连接该来源。',
        ),
        handling: DappBridgeUiHandling.notify,
      );
    case DappBridgeErrorCode.permissionDenied:
      return DappBridgeErrorUiHint(
        title: _s(appStrings, 'dapp_bridge_err_permission_denied', '权限不足'),
        suggestion: _s(
          appStrings,
          'dapp_bridge_err_permission_denied_suggestion',
          '请在会话设置中开启对应权限（Sign/SendTx）。',
        ),
        handling: DappBridgeUiHandling.notify,
      );
    case DappBridgeErrorCode.executionFailed:
      return DappBridgeErrorUiHint(
        title: _s(appStrings, 'dapp_bridge_err_execution_failed', '执行失败'),
        suggestion: _s(
          appStrings,
          'dapp_bridge_err_execution_failed_suggestion',
          '可稍后重试，并检查账户绑定与网络状态。',
        ),
        handling: DappBridgeUiHandling.notify,
      );
    case DappBridgeErrorCode.invalidOrigin:
      return DappBridgeErrorUiHint(
        title: _s(appStrings, 'dapp_bridge_err_invalid_origin', '来源校验失败'),
        suggestion: _s(
          appStrings,
          'dapp_bridge_err_invalid_origin_suggestion',
          '请确认当前页面域名与已连接会话一致。',
        ),
        handling: DappBridgeUiHandling.notify,
      );
    case DappBridgeErrorCode.unsupportedMethod:
      return DappBridgeErrorUiHint(
        title: _s(appStrings, 'dapp_bridge_err_unsupported_method', '方法不支持'),
        suggestion: _s(
          appStrings,
          'dapp_bridge_err_unsupported_method_suggestion',
          '请升级 DApp 侧接入代码或改用支持的方法名。',
        ),
        handling: DappBridgeUiHandling.notify,
      );
    case DappBridgeErrorCode.authFlowAborted:
      return DappBridgeErrorUiHint(
        title: _s(appStrings, 'dapp_bridge_err_flow_aborted', '授权流程中断'),
        suggestion: _s(
          appStrings,
          'dapp_bridge_err_flow_aborted_suggestion',
          '请重新发起请求。',
        ),
        handling: DappBridgeUiHandling.notify,
      );
    case DappBridgeErrorCode.bridgeInvalidPayload:
      return DappBridgeErrorUiHint(
        title: _s(appStrings, 'dapp_bridge_err_payload_invalid', '桥接消息非法'),
        suggestion: _s(
          appStrings,
          'dapp_bridge_err_payload_invalid_suggestion',
          '请确认 DApp 按 JSON 对象格式发送请求。',
        ),
        handling: DappBridgeUiHandling.notify,
      );
    case DappBridgeErrorCode.bridgeHandlerException:
      return DappBridgeErrorUiHint(
        title: _s(appStrings, 'dapp_bridge_err_handler_exception', '桥接处理异常'),
        suggestion: _s(
          appStrings,
          'dapp_bridge_err_handler_exception_suggestion',
          '请重试，若持续失败请记录日志排查。',
        ),
        handling: DappBridgeUiHandling.notify,
      );
    default:
      return DappBridgeErrorUiHint(
        title: _s(appStrings, 'dapp_bridge_err_unknown', '未知错误'),
        suggestion: _s(
          appStrings,
          'dapp_bridge_err_unknown_suggestion',
          '请稍后重试并检查日志。',
        ),
        handling: DappBridgeUiHandling.notify,
      );
  }
}
