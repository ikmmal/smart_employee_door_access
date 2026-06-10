from __future__ import annotations

from typing import Optional

from smartcard.System import readers


class NFCReaderError(Exception):
    """Raised when the NFC reader or card cannot be accessed cleanly."""


class ACR122UReader:
    GET_UID_APDU = [0xFF, 0xCA, 0x00, 0x00, 0x00]

    def __init__(self, reader_name_hint: str = "ACR122U") -> None:
        self.reader_name_hint = reader_name_hint
        self._last_seen_uid: Optional[str] = None

    def poll_uid(self) -> Optional[str]:
        reader = self._select_reader()

        try:
            uid = self._read_uid(reader)
        except Exception as exc:
            if self._is_no_card_error(exc):
                self._last_seen_uid = None
                return None
            raise NFCReaderError(f"Failed to read NFC tag UID: {exc}") from exc

        if uid == self._last_seen_uid:
            return None

        self._last_seen_uid = uid
        return uid

    def _select_reader(self):
        available_readers = self._list_readers()
        hint = self.reader_name_hint.lower().strip()

        if not hint:
            return available_readers[0]

        for reader in available_readers:
            if hint in str(reader).lower():
                return reader

        reader_names = ", ".join(str(reader) for reader in available_readers)
        raise NFCReaderError(
            f'No reader matching "{self.reader_name_hint}" was found. Available readers: {reader_names}'
        )

    def _list_readers(self):
        try:
            available_readers = readers()
        except Exception as exc:
            raise NFCReaderError(
                "Unable to enumerate smart card readers. Confirm the PC/SC service is running."
            ) from exc

        if not available_readers:
            raise NFCReaderError(
                "No smart card readers detected. Confirm the ACR122U reader is connected."
            )
        return available_readers

    def _read_uid(self, reader) -> str:
        connection = reader.createConnection()
        connection.connect()
        response, sw1, sw2 = connection.transmit(self.GET_UID_APDU)

        if (sw1, sw2) != (0x90, 0x00):
            raise NFCReaderError(
                f"Reader returned unexpected status words: SW1={sw1:02X}, SW2={sw2:02X}"
            )

        if not response:
            raise NFCReaderError("Reader returned an empty UID response.")

        return "".join(f"{byte:02X}" for byte in response)

    @staticmethod
    def _is_no_card_error(exc: Exception) -> bool:
        error_text = f"{exc.__class__.__name__} {exc}".lower()
        no_card_markers = (
            "no card",
            "card is absent",
            "no smart card",
            "removed card",
            "not transacted",
            "card was reset",
            "sharing violation",
        )
        return any(marker in error_text for marker in no_card_markers)
