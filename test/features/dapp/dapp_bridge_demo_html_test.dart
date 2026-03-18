import 'package:flutter_test/flutter_test.dart';
import 'package:xonovo_wallet/features/dapp/presentation/dapp_bridge_demo_html.dart';

void main() {
  test('bridge demo html injects auto smoke flag', () {
    final off = buildDappBridgeDemoHtml(autoRunSmoke: false);
    final on = buildDappBridgeDemoHtml(autoRunSmoke: true);

    expect(off, contains('const AUTO_RUN_SMOKE = false;'));
    expect(on, contains('const AUTO_RUN_SMOKE = true;'));
    expect(on, isNot(contains('__XONOVO_AUTO_RUN_SMOKE__')));
  });
}
