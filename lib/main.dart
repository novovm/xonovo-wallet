import 'package:flutter/material.dart';
import 'package:novovm_wallet_sdk/novovm_wallet_sdk.dart';

import 'app/xonovo_wallet_app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final ffiBridge = FfiAoemLiteBridge.tryLoad();
  if (ffiBridge != null) {
    setAoemBridgeToGlobal(
      CompositeAoemBridge(
        primary: ffiBridge,
        fallback: const MethodChannelAoemBridge(),
      ),
    );
  } else {
    setAoemBridgeToGlobal(const MethodChannelAoemBridge());
  }
  runApp(const XonovoWalletApp());
}
