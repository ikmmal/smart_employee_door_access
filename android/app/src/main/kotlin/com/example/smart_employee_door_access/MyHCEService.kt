package com.example.smart_employee_door_access

import android.nfc.cardemulation.HostApduService
import android.os.Bundle
import android.util.Log

class MyHCEService : HostApduService() {
    companion object {
        private const val TAG = "MyHCEService"

        private val SELECT_AID_APDU = byteArrayOf(
            0x00.toByte(),
            0xA4.toByte(),
            0x04.toByte(),
            0x00.toByte(),
            0x07.toByte(),
            0xF0.toByte(),
            0x01.toByte(),
            0x02.toByte(),
            0x03.toByte(),
            0x04.toByte(),
            0x05.toByte(),
            0x06.toByte(),
            0x00.toByte()
        )

        private val SELECT_AID_APDU_NO_LE = SELECT_AID_APDU.copyOfRange(0, 12)
        private val READ_BINARY_APDU_HEADER = byteArrayOf(0x00.toByte(), 0xB0.toByte())
        private val ACR_GET_DATA_APDU_HEADER = byteArrayOf(0xFF.toByte(), 0xCA.toByte())

        private val SW_SUCCESS = byteArrayOf(0x90.toByte(), 0x00.toByte())
        private val SW_CLA_NOT_SUPPORTED = byteArrayOf(0x6E.toByte(), 0x00.toByte())
        private val SW_INS_NOT_SUPPORTED = byteArrayOf(0x6D.toByte(), 0x00.toByte())
    }

    override fun processCommandApdu(commandApdu: ByteArray?, extras: Bundle?): ByteArray {
        if (commandApdu == null) {
            return SW_INS_NOT_SUPPORTED
        }

        Log.d(TAG, "APDU received: ${toHex(commandApdu)}")
        notifyReaderInteractionIfNeeded()

        return when {
            isSelectAidCommand(commandApdu) -> buildPayloadResponse("SELECT")
            isReadBinaryCommand(commandApdu) -> buildPayloadResponse("READ_BINARY")
            isAcrGetDataCommand(commandApdu) -> buildPayloadResponse("ACR_GET_DATA")
            commandApdu.isNotEmpty() &&
                commandApdu[0] != 0x00.toByte() &&
                commandApdu[0] != 0xFF.toByte() -> SW_CLA_NOT_SUPPORTED
            else -> SW_INS_NOT_SUPPORTED
        }
    }

    override fun onDeactivated(reason: Int) {
        Log.d(TAG, "HCE deactivated reason=$reason")
        HceBridge.notifyLinkDeactivatedAfterApdu(reason)
    }

    private fun notifyReaderInteractionIfNeeded() {
        if (HceBridge.currentTokenOrNull() != null) {
            HceBridge.markApduInteraction()
            HceBridge.notifyWaveDetected()
        }
    }

    private fun buildPayloadResponse(source: String): ByteArray {
        val payload = HceBridge.buildPayloadOrNull().orEmpty()
        val payloadBytes = payload.toByteArray(Charsets.UTF_8)

        if (HceBridge.currentTokenOrNull() != null) {
            HceBridge.notifyTokenValidated()
        }

        val response = concat(payloadBytes, SW_SUCCESS)
        Log.d(TAG, "APDU response sent from $source: payload=\"$payload\" bytes=${response.size}")
        return response
    }

    private fun isSelectAidCommand(command: ByteArray): Boolean {
        return command.contentEquals(SELECT_AID_APDU) ||
            command.contentEquals(SELECT_AID_APDU_NO_LE)
    }

    private fun isReadBinaryCommand(command: ByteArray): Boolean {
        return command.size >= 2 &&
            command.copyOfRange(0, 2).contentEquals(READ_BINARY_APDU_HEADER)
    }

    private fun isAcrGetDataCommand(command: ByteArray): Boolean {
        return command.size >= 2 &&
            command.copyOfRange(0, 2).contentEquals(ACR_GET_DATA_APDU_HEADER)
    }

    private fun concat(first: ByteArray, second: ByteArray): ByteArray {
        val result = ByteArray(first.size + second.size)
        System.arraycopy(first, 0, result, 0, first.size)
        System.arraycopy(second, 0, result, first.size, second.size)
        return result
    }

    private fun toHex(bytes: ByteArray): String {
        return bytes.joinToString("") { "%02X".format(it) }
    }
}
