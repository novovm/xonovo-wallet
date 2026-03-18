import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'package:xonovo_wallet/app/xonovo_wallet_app.dart';
import 'package:xonovo_wallet/core/i18n/app_localizations.dart';

void main() {
  testWidgets('renders wallet shell', (WidgetTester tester) async {
    FlutterSecureStorage.setMockInitialValues(<String, String>{
      'wallet.app.locale': 'zh_CN',
    });
    await tester.pumpWidget(const XonovoWalletApp());
    await tester.pump(const Duration(milliseconds: 200));

    const locale = Locale('zh', 'CN');
    expect(
      find.text(AppStrings(locale).t('tab_wallet')),
      findsAtLeastNWidgets(2),
    );
    expect(find.text('DApp'), findsOneWidget);
  });
}
