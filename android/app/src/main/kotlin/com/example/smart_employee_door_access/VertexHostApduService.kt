package com.example.smart_employee_door_access

import android.nfc.cardemulation.HostApduService
import android.os.Bundle
import android.util.Log

class VertexHostApduService : HostApduService() {
    companion object {
        private const val TAG = "VertexHostApdu"

        // 00 A4 04 00 ... (SELECT by AID)
        private val SELECT_APDU_HEADER = byteArrayOf(
            0x00.toByte(),
            0xA4.toByte(),
            0x04.toByte(),
            0x00.toByte()
        )

        // Custom command used by ACR122U/backend reader side to request payload.
        // CLA INS P1 P2
        private val READ_TOKEN_APDU = byteArrayOf(
            0x80.toByte(),
            0xCA.toByte(),
            0x00.toByte(),
            0x00.toByte()
        )

        private val SW_SUCCESS = byteArrayOf(0x90.toByte(), 0x00.toByte())
        private val SW_CLA_NOT_SUPPORTED = byteArrayOf(0x6E.toByte(), 0x00.toByte())
        private val SW_INS_NOT_SUPPORTED = byteArrayOf(0x6D.toByte(), 0x00.toByte())
        private val SW_CONDITIONS_NOT_SATISFIED = byteArrayOf(0x69.toByte(), 0x85.toByte())
    }

    override fun processCommandApdu(commandApdu: ByteArray?, extras: Bundle?): ByteArray {
        if (commandApdu == null) {
            return SW_INS_NOT_SUPPORTED
        }

        Log.d(TAG, "HCE APDU request received: ${toHex(commandApdu)}")

        // If any APDU reaches us while token is active, we already know
        // the reader touched the phone, so emit wave_detected early.
        if (HceBridge.currentTokenOrNull() != null) {
            HceBridge.markApduInteraction()
            HceBridge.notifyWaveDetected()
        }

        return when {
            isSelectAidApdu(commandApdu) -> {
                val token = HceBridge.currentTokenOrNull()
                if (token != null) {
                    Log.d(TAG, "HCE APDU response sent: SELECT_OK session=${token.sessionId}")
                    // Return lightweight data + success for broader reader compatibility.
                    val ack = "VERTEX_SELECT_OK".toByteArray(Charsets.UTF_8)
                    return concat(ack, SW_SUCCESS)
                } else {
                    Log.d(TAG, "HCE APDU response sent: SELECT_REJECTED no active token")
                    SW_CONDITIONS_NOT_SATISFIED
                }
            }

            isAcrUidLikeCommand(commandApdu) -> {
                // Some ACR122U stacks send pseudo APDU-like forms.
                // Reply with active payload if token is active.
                val payload = HceBridge.buildPayloadOrNull()
                if (payload == null) {
                    Log.d(TAG, "HCE APDU response sent: ACR_UID_REJECTED inactive")
                    SW_CONDITIONS_NOT_SATISFIED
                } else {
                    HceBridge.notifyTokenValidated()
                    val payloadBytes = payload.toByteArray(Charsets.UTF_8)
                    val response = concat(payloadBytes, SW_SUCCESS)
                    Log.d(TAG, "HCE APDU response sent: ACR_UID_OK bytes=${response.size}")
                    response
                }
            }

            isReadTokenApdu(commandApdu) || isReadBinaryApdu(commandApdu) -> {
                val payload = HceBridge.buildPayloadOrNull()
                if (payload == null) {
                    Log.d(TAG, "HCE APDU response sent: TOKEN_REJECTED expired/inactive")
                    SW_CONDITIONS_NOT_SATISFIED
                } else {
                    HceBridge.notifyTokenValidated()
                    val payloadBytes = payload.toByteArray(Charsets.UTF_8)
                    val response = concat(payloadBytes, SW_SUCCESS)
                    Log.d(TAG, "HCE APDU response sent: TOKEN_OK bytes=${response.size}")
                    response
                }
            }

            commandApdu.isNotEmpty() && commandApdu[0] != 0x00.toByte() && commandApdu[0] != 0x80.toByte() && commandApdu[0] != 0xFF.toByte() -> {
                SW_CLA_NOT_SUPPORTED
            }

            else -> {
                // Unknown APDU, but still keep transport responsive.
                val token = HceBridge.currentTokenOrNull()
                if (token != null) {
                    Log.d(TAG, "HCE APDU response sent: UNKNOWN_BUT_ACTIVE session=${token.sessionId}")
                    SW_SUCCESS
                } else {
                    SW_CONDITIONS_NOT_SATISFIED
                }
            }
        }
    }

    override fun onDeactivated(reason: Int) {
        Log.d(TAG, "HCE link deactivated reason=$reason")
        HceBridge.notifyLinkDeactivatedAfterApdu(reason)
    }

    private fun isSelectAidApdu(command: ByteArray): Boolean {
        if (command.size < 4) return false
        val headerMatch = command.copyOfRange(0, 4).contentEquals(SELECT_APDU_HEADER)
        return headerMatch
    }

    private fun isReadTokenApdu(command: ByteArray): Boolean {
        if (command.size < 4) return false
        // Accept both 4-byte and 5-byte (with Le) variants.
        return command.copyOfRange(0, 4).contentEquals(READ_TOKEN_APDU)
    }

    private fun isReadBinaryApdu(command: ByteArray): Boolean {
        if (command.size < 2) return false
        // 00 B0 ... (READ BINARY)
        return command[0] == 0x00.toByte() && command[1] == 0xB0.toByte()
    }

    private fun isAcrUidLikeCommand(command: ByteArray): Boolean {
        if (command.size < 2) return false
        // FF CA ... often used by some ACR122U stacks.
        return command[0] == 0xFF.toByte() && command[1] == 0xCA.toByte()
    }

    private fun concat(first: ByteArray, second: ByteArray): ByteArray {
        val result = ByteArray(first.size + second.size)
        System.arraycopy(first, 0, result, 0, first.size)
        System.arraycopy(second, 0, result, first.size, second.size)
        return result
    }

    private fun toHex(input: ByteArray): String {
        return input.joinToString("") { eachByte ->
            "%02X".format(eachByte)
        }
    }
}
