package com.example.smart_employee_door_access

import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val METHODS_CHANNEL = "vertex_hce/methods"
        private const val EVENTS_CHANNEL = "vertex_hce/events"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHODS_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isSupported" -> {
                        result.success(HceBridge.isSupported(applicationContext))
                    }

                    "activateToken" -> {
                        val userId = call.argument<String>("userId")
                        val token = call.argument<String>("token")
                        val expiresAtMs = call.argument<Number>("expiresAtMs")?.toLong()
                        val sessionId = call.argument<String>("sessionId")
                            ?: "session_${System.currentTimeMillis()}"
                        val payload = call.argument<String>("payload")

                        if (userId.isNullOrBlank() || token.isNullOrBlank() || expiresAtMs == null) {
                            result.error(
                                "INVALID_ARGS",
                                "activateToken requires userId, token, and expiresAtMs",
                                null
                            )
                        } else {
                            HceBridge.activateToken(
                                userId = userId,
                                token = token,
                                expiresAtMs = expiresAtMs,
                                sessionId = sessionId,
                                payload = payload
                            )
                            result.success(null)
                        }
                    }

                    "setMessagePayload" -> {
                        val payload = call.argument<String>("payload")
                        if (payload.isNullOrBlank()) {
                            result.error(
                                "INVALID_ARGS",
                                "setMessagePayload requires a non-empty payload",
                                null
                            )
                        } else {
                            HceBridge.setMessagePayload(payload)
                            result.success(null)
                        }
                    }

                    "deactivateToken" -> {
                        val reason = call.argument<String>("reason") ?: "manual"
                        HceBridge.deactivateToken(reason)
                        result.success(null)
                    }

                    "getTokenState" -> {
                        result.success(HceBridge.tokenState())
                    }

                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENTS_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    HceBridge.setEventSink(events)
                }

                override fun onCancel(arguments: Any?) {
                    HceBridge.setEventSink(null)
                }
            })
    }
}
