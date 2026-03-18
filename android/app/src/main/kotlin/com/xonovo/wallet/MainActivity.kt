package com.xonovo.wallet

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.UUID

class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val DAPP_CALLBACK_CHANNEL = "com.xonovo.wallet/dapp_callback"
        private const val DELIVER_METHOD = "deliverCallbackEvent"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, DAPP_CALLBACK_CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method != DELIVER_METHOD) {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val args = call.arguments as? Map<*, *>
                val event = args?.get("event") as? Map<*, *>
                val eventId = event?.get("id")?.toString()?.trim().orEmpty()
                if (eventId.isEmpty()) {
                    result.success(
                        mapOf(
                            "delivered" to false,
                            "message" to "missing event.id",
                        ),
                    )
                    return@setMethodCallHandler
                }
                result.success(
                    mapOf(
                        "delivered" to true,
                        "externalId" to "android_${UUID.randomUUID()}",
                        "message" to "delivered_by_android_stub",
                    ),
                )
            }
    }
}
