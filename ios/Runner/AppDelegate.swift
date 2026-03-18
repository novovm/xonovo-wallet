import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  private let dappCallbackChannelName = "com.xonovo.wallet/dapp_callback"
  private let deliverMethodName = "deliverCallbackEvent"

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    if let flutterViewController = window?.rootViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(
        name: dappCallbackChannelName,
        binaryMessenger: flutterViewController.binaryMessenger
      )
      channel.setMethodCallHandler { [weak self] call, result in
        self?.handleDappCallback(call: call, result: result)
      }
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  private func handleDappCallback(call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == deliverMethodName else {
      result(FlutterMethodNotImplemented)
      return
    }
    guard
      let args = call.arguments as? [String: Any],
      let event = args["event"] as? [String: Any],
      let eventId = event["id"] as? String,
      !eventId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    else {
      result([
        "delivered": false,
        "message": "missing event.id",
      ])
      return
    }
    result([
      "delivered": true,
      "externalId": "ios_\(UUID().uuidString)",
      "message": "delivered_by_ios_stub",
    ])
  }
}
