from __future__ import annotations

import logging
import os
import time
from dataclasses import dataclass
from pathlib import Path
from typing import Optional

from dotenv import load_dotenv

from acr122u_reader import ACR122UReader, NFCReaderError
from firebase_service import FirebaseService, FirebaseServiceError

DOOR_ID = "door_1"
DEFAULT_POLL_INTERVAL_SECONDS = 0.5
DEFAULT_DUPLICATE_SCAN_COOLDOWN_SECONDS = 3.0


@dataclass(slots=True)
class ScanResult:
    status: str
    message: str
    uid: str
    employee_id: Optional[str] = None
    employee_name: Optional[str] = None


class AccessController:
    def __init__(self, firebase_service: FirebaseService, cooldown_seconds: float) -> None:
        self.firebase_service = firebase_service
        self.cooldown_seconds = cooldown_seconds
        self._last_scan_times: dict[str, float] = {}

    def process_uid(self, raw_uid: str) -> ScanResult:
        uid = self.firebase_service.normalize_uid(raw_uid)
        now = time.monotonic()

        if self._is_duplicate_scan(uid, now):
            message = f"Duplicate scan ignored for UID {uid} during cooldown window."
            self.firebase_service.save_access_log(
                uid=uid,
                door_id=DOOR_ID,
                status="cooldown",
                message=message,
                reason="duplicate_scan",
            )
            return ScanResult(status="cooldown", message=message, uid=uid)

        employee = self.firebase_service.get_employee_by_uid(uid)

        if employee is None:
            message = f"Access denied. UID {uid} is not registered."
            self.firebase_service.save_access_log(
                uid=uid,
                door_id=DOOR_ID,
                status="denied",
                message=message,
                reason="uid_not_registered",
            )
            return ScanResult(status="denied", message=message, uid=uid)

        if not self.firebase_service.is_door_allowed(employee, DOOR_ID):
            employee_name = self.firebase_service.get_employee_name(employee)
            employee_role = employee.get("role", "unknown")
            message = (
                f"Access denied. {employee_name} ({employee_role}) is not allowed to access {DOOR_ID}."
            )
            self.firebase_service.save_access_log(
                uid=uid,
                door_id=DOOR_ID,
                status="denied",
                message=message,
                reason="door_not_allowed",
                employee=employee,
            )
            return ScanResult(
                status="denied",
                message=message,
                uid=uid,
                employee_id=employee["employee_id"],
                employee_name=employee_name,
            )

        self.firebase_service.save_attendance(employee=employee, door_id=DOOR_ID, uid=uid)
        employee_name = self.firebase_service.get_employee_name(employee)
        message = f"Access granted to {employee_name} for {DOOR_ID}."
        self.firebase_service.save_access_log(
            uid=uid,
            door_id=DOOR_ID,
            status="granted",
            message=message,
            reason="access_granted",
            employee=employee,
        )
        return ScanResult(
            status="granted",
            message=message,
            uid=uid,
            employee_id=employee["employee_id"],
            employee_name=employee_name,
        )

    def _is_duplicate_scan(self, uid: str, now: float) -> bool:
        last_seen = self._last_scan_times.get(uid)
        if last_seen is not None and (now - last_seen) < self.cooldown_seconds:
            return True

        self._last_scan_times[uid] = now
        return False


def configure_logging() -> None:
    log_level = os.getenv("LOG_LEVEL", "INFO").upper()
    logging.basicConfig(
        level=getattr(logging, log_level, logging.INFO),
        format="%(asctime)s | %(levelname)s | %(name)s | %(message)s",
    )


def resolve_credentials_path() -> str:
    raw_path = os.getenv("FIREBASE_CREDENTIALS_PATH", "serviceAccountKey.json").strip()
    path = Path(raw_path)
    if path.is_absolute():
        return str(path)
    return str((Path(__file__).resolve().parent / path).resolve())


def build_services() -> tuple[ACR122UReader, AccessController, float]:
    database_url = os.getenv("FIREBASE_DATABASE_URL", "").strip()
    if not database_url:
        raise ValueError("Missing FIREBASE_DATABASE_URL in environment configuration.")

    poll_interval = float(
        os.getenv("POLL_INTERVAL_SECONDS", str(DEFAULT_POLL_INTERVAL_SECONDS)).strip()
    )
    cooldown_seconds = float(
        os.getenv(
            "DUPLICATE_SCAN_COOLDOWN_SECONDS",
            str(DEFAULT_DUPLICATE_SCAN_COOLDOWN_SECONDS),
        ).strip()
    )
    reader_name_hint = os.getenv("NFC_READER_NAME_HINT", "ACR122U").strip()

    firebase_service = FirebaseService(
        database_url=database_url,
        credentials_path=resolve_credentials_path(),
    )
    reader = ACR122UReader(reader_name_hint=reader_name_hint)
    controller = AccessController(
        firebase_service=firebase_service,
        cooldown_seconds=cooldown_seconds,
    )
    return reader, controller, poll_interval


def run() -> None:
    load_dotenv(Path(__file__).resolve().parent / ".env")
    configure_logging()
    logger = logging.getLogger("main")

    try:
        reader, controller, poll_interval = build_services()
    except (FirebaseServiceError, ValueError) as exc:
        logger.exception("Startup failed: %s", exc)
        raise SystemExit(1) from exc

    logger.info("Door access backend started for %s.", DOOR_ID)

    while True:
        try:
            uid = reader.poll_uid()
            if uid is None:
                time.sleep(poll_interval)
                continue

            result = controller.process_uid(uid)
            log_method = logger.info if result.status == "granted" else logger.warning
            log_method(result.message)
        except KeyboardInterrupt:
            logger.info("Shutdown requested by user.")
            break
        except (FirebaseServiceError, NFCReaderError, ValueError) as exc:
            logger.exception("Recoverable runtime error: %s", exc)
            time.sleep(1.0)
        except Exception as exc:  # pragma: no cover - final safety net for hardware/runtime issues
            logger.exception("Unexpected fatal error: %s", exc)
            time.sleep(1.0)


if __name__ == "__main__":
    run()
