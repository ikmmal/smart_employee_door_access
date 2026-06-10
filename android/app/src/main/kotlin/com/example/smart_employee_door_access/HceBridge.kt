package com.example.smart_employee_door_access

import android.content.Context
import android.content.pm.PackageManager
import android.nfc.NfcAdapter
import android.os.Handler
import android.os.Looper
import android.util.Log
import io.flutter.plugin.common.EventChannel

object HceBridge {
    private const val TAG = "VertexHceBridge"
    private const val DEFAULT_PAYLOAD = "HELLO_FROM_FLUTTER"

    data class ActiveToken(
        val userId: String,
        val token: String,
        val expiresAtMs: Long,
        val sessionId: String,
        val payload: String,
        val hadApdu: Boolean = false
    )

    @Volatile
    private var activeToken: ActiveToken? = null

    @Volatile
    private var eventSink: EventChannel.EventSink? = null

    @Volatile
    private var configuredPayload: String = DEFAULT_PAYLOAD

    private val mainHandler = Handler(Looper.getMainLooper())

    fun setEventSink(sink: EventChannel.EventSink?) {
        eventSink = sink
    }

    fun isSupported(context: Context): Boolean {
        val hasNfc = context.packageManager.hasSystemFeature(PackageManager.FEATURE_NFC)
        val hasHce = context.packageManager.hasSystemFeature(PackageManager.FEATURE_NFC_HOST_CARD_EMULATION)
        val hasAdapter = NfcAdapter.getDefaultAdapter(context) != null
        return hasNfc && hasHce && hasAdapter
    }

    fun activateToken(
        userId: String,
        token: String,
        expiresAtMs: Long,
        sessionId: String,
        payload: String? = null
    ) {
        val resolvedPayload = payload?.takeIf { it.isNotBlank() }
            ?: token.takeIf { it.isNotBlank() }
            ?: configuredPayload
        activeToken = ActiveToken(
            userId = userId,
            token = token,
            expiresAtMs = expiresAtMs,
            sessionId = sessionId,
            payload = resolvedPayload
        )
        Log.d(TAG, "token activated for userId=$userId sessionId=$sessionId expiresAtMs=$expiresAtMs")
        emitEvent(
            type = "token_activated",
            payload = mapOf(
                "userId" to userId,
                "sessionId" to sessionId,
                "expiresAtMs" to expiresAtMs
            )
        )
    }

    fun setMessagePayload(message: String) {
        val resolvedMessage = message.ifBlank { DEFAULT_PAYLOAD }
        configuredPayload = resolvedMessage
        val current = activeToken
        if (current != null) {
            activeToken = current.copy(payload = resolvedMessage)
        }
        Log.d(TAG, "configured HCE payload updated length=${resolvedMessage.length}")
    }

    fun deactivateToken(reason: String) {
        val existing = activeToken
        if (existing != null) {
            Log.d(TAG, "token deactivated reason=$reason sessionId=${existing.sessionId}")
            emitEvent(
                type = "token_deactivated",
                payload = mapOf(
                    "reason" to reason,
                    "sessionId" to existing.sessionId
                )
            )
        }
        activeToken = null
    }

    fun markApduInteraction() {
        val current = activeToken ?: return
        if (!current.hadApdu) {
            activeToken = current.copy(hadApdu = true)
        }
    }

    fun currentTokenOrNull(): ActiveToken? {
        val current = activeToken ?: return null
        val now = System.currentTimeMillis()
        if (now > current.expiresAtMs) {
            Log.d(TAG, "token expired sessionId=${current.sessionId}")
            emitEvent(
                type = "token_expired",
                payload = mapOf(
                    "sessionId" to current.sessionId,
                    "expiredAtMs" to now
                )
            )
            activeToken = null
            return null
        }
        return current
    }

    fun buildPayloadOrNull(): String? {
        val current = currentTokenOrNull()
        return current?.payload ?: configuredPayload
    }

    fun notifyTokenValidated() {
        val current = currentTokenOrNull() ?: return
        emitEvent(
            type = "token_validated",
            payload = mapOf(
                "userId" to current.userId,
                "sessionId" to current.sessionId,
                "validatedAtMs" to System.currentTimeMillis()
            )
        )
    }

    fun notifyWaveDetected() {
        val current = currentTokenOrNull() ?: return
        markApduInteraction()
        emitEvent(
            type = "wave_detected",
            payload = mapOf(
                "userId" to current.userId,
                "sessionId" to current.sessionId,
                "detectedAtMs" to System.currentTimeMillis()
            )
        )
    }

    fun notifyLinkDeactivatedAfterApdu(reason: Int) {
        val current = activeToken ?: return
        if (!current.hadApdu) {
            return
        }
        emitEvent(
            type = "link_deactivated_after_apdu",
            payload = mapOf(
                "userId" to current.userId,
                "sessionId" to current.sessionId,
                "reason" to reason,
                "atMs" to System.currentTimeMillis()
            )
        )
    }

    fun tokenState(): Map<String, Any?> {
        val current = activeToken
        return if (current == null) {
            mapOf(
                "active" to false,
                "hadApdu" to false,
                "payload" to configuredPayload
            )
        } else {
            mapOf(
                "active" to true,
                "userId" to current.userId,
                "sessionId" to current.sessionId,
                "expiresAtMs" to current.expiresAtMs,
                "hadApdu" to current.hadApdu,
                "payload" to current.payload
            )
        }
    }

    private fun emitEvent(type: String, payload: Map<String, Any?>) {
        val event = HashMap<String, Any?>()
        event["type"] = type
        payload.forEach { (key, value) -> event[key] = value }
        mainHandler.post {
            try {
                eventSink?.success(event)
            } catch (e: Exception) {
                Log.d(TAG, "emitEvent ignored: ${e.message}")
            }
        }
    }
}
