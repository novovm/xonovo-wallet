import 'package:flutter_test/flutter_test.dart';
import 'package:xonovo_wallet/features/dapp/domain/dapp_bridge_error.dart';

void main() {
  test('USER_REJECTED maps to silent handling', () {
    final hint = resolveDappBridgeErrorUiHint(DappBridgeErrorCode.userRejected);
    expect(hint.title, '用户已拒绝');
    expect(hint.handling, DappBridgeUiHandling.silent);
  });

  test('INVALID_PARAMS maps to notify handling', () {
    final hint = resolveDappBridgeErrorUiHint(
      DappBridgeErrorCode.invalidParams,
    );
    expect(hint.title, '请求参数错误');
    expect(hint.handling, DappBridgeUiHandling.notify);
  });

  test('unknown code falls back to generic strategy', () {
    final hint = resolveDappBridgeErrorUiHint('SOME_UNKNOWN_CODE');
    expect(hint.title, '未知错误');
    expect(hint.handling, DappBridgeUiHandling.notify);
  });
}
