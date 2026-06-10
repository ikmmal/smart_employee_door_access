#!/usr/bin/env python3
"""
ACR122U → Firestore bridge for VERTEX Flutter app.

Writes documents to collection `nfc_scans` compatible with HomeScreen laptop_bridge flow:
  - source: "laptop_bridge"
  - aidMatched / tokenValidated: True (Firestore boolean)
  - createdAtMs: Unix epoch milliseconds (required for Flutter orderBy listeners)

Flutter expects the user to tap Wave first (`armedAtMs`); then each new scan doc
after that moment is processed.

Requires: firebase-admin, pyscard (smartcard).
Place serviceAccountKey.json next to this script or set FIREBASE_CREDENTIALS path.
"""

from __future__ import annotations

import os
import sys
import time
import traceback

import firebase_admin
from firebase_admin import credentials, firestore
from smartcard.System import readers

SCAN_COOLDOWN_SECONDS = 2
READER_NAME_HINT = os.getenv("ACR122U_HINT", "ACR122U")
CREDENTIALS_PATH = os.getenv(
    "FIREBASE_CREDENTIALS",
    os.path.join(os.path.dirname(os.path.abspath(__file__)), "serviceAccountKey.json"),
)

GET_UID_APDU = [0xFF, 0xCA, 0x00, 0x00, 0x00]
SW_SUCCESS = (0x90, 0x00)


def _pick_reader():
    rs = readers()
    if not rs:
        raise RuntimeError("Tiada pembaca kad dikesan — sambung ACR122U dan pastikan PC/SC aktif.")
    hint = READER_NAME_HINT.lower().strip()
    if hint:
        for r in rs:
            if hint in str(r).lower():
                return r
        names = ", ".join(str(x) for x in rs)
        raise RuntimeError(
            f'Tiada pembaca "{READER_NAME_HINT}". Tersedia: {names}',
        )
    return rs[0]


def _is_no_card(exc: BaseException) -> bool:
    t = f"{exc.__class__.__name__} {exc}".lower()
    return any(
        m in t
        for m in (
            "no card",
            "card is absent",
            "no smart card",
            "removed card",
            "unable to connect",
            "sharing violation",
        )
    )


def _init_firebase():
    if firebase_admin._apps:
        return firestore.client()
    if not os.path.isfile(CREDENTIALS_PATH):
        raise FileNotFoundError(
            f"Fail kunci tidak dijumpai: {CREDENTIALS_PATH}\n"
            "Letakkan serviceAccountKey.json dalam folder backend/ atau set FIREBASE_CREDENTIALS.",
        )
    cred = credentials.Certificate(CREDENTIALS_PATH)
    firebase_admin.initialize_app(cred)
    print("Firebase disambungkan.")
    return firestore.client()


def main():
    db = _init_firebase()
    reader = _pick_reader()
    print(f"Pembaca: {reader}")

    collection = db.collection("nfc_scans")
    last_uid = None
    last_scan_time = 0.0
    last_message_time = 0.0

    while True:
        connection = reader.createConnection()
        try:
            connection.connect()
            response, sw1, sw2 = connection.transmit(GET_UID_APDU)

            uid = "".join(f"{x:02X}" for x in response).upper() if response else ""
            if uid and (sw1, sw2) == SW_SUCCESS:
                now = time.time()
                now_ms = int(now * 1000)

                if uid != last_uid or (now - last_scan_time) > SCAN_COOLDOWN_SECONDS:
                    scan_data = {
                        "uid": uid,
                        "cardUid": uid,
                        "source": "laptop_bridge",
                        "aidMatched": True,
                        "tokenValidated": True,
                        "doorId": "selected_in_app",
                        "createdAtMs": now_ms,
                        "timestamp": firestore.SERVER_TIMESTAMP,
                    }
                    collection.add(scan_data)

                    print("Scan dihantar ke Firestore | UID:", uid, "| createdAtMs:", now_ms)

                    last_uid = uid
                    last_scan_time = now
                else:
                    if now - last_message_time > 2:
                        print("Sila keluarkan kad dan tepuk semula untuk imbas baharu.")
                        last_message_time = now
            time.sleep(0.12)
        except KeyboardInterrupt:
            print("\nBridge dihentikan.")
            break
        except Exception as e:
            if not _is_no_card(e):
                print("RALAT pembaca:", e, file=sys.stderr)
                traceback.print_exc(limit=4)
            time.sleep(0.35)
        finally:
            try:
                connection.disconnect()
            except Exception:
                pass


if __name__ == "__main__":
    main()
