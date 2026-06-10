from __future__ import annotations

import os
from datetime import datetime
from typing import Any, Iterable, Optional

import firebase_admin
from firebase_admin import credentials, db


class FirebaseServiceError(Exception):
    """Raised when Firebase operations fail."""


class FirebaseService:
    UID_FIELD_CANDIDATES = ("nfc_uid", "nfcUid", "uid", "card_uid", "cardUid")
    NAME_FIELD_CANDIDATES = ("name", "full_name", "fullName", "employee_name")

    def __init__(self, database_url: str, credentials_path: str) -> None:
        self.database_url = database_url.strip()
        self.credentials_path = credentials_path.strip()
        self._initialize_app()

    def get_employee_by_uid(self, uid: str) -> Optional[dict[str, Any]]:
        normalized_uid = self.normalize_uid(uid)

        try:
            employees = db.reference("/employees").get() or {}
        except Exception as exc:
            raise FirebaseServiceError("Failed to load employees from Firebase.") from exc

        for employee_id, employee in self._iter_employee_records(employees):
            employee_uid = self._extract_uid(employee)
            if employee_uid and self.normalize_uid(employee_uid) == normalized_uid:
                record = dict(employee)
                record["employee_id"] = employee_id
                return record
        return None

    def is_door_allowed(self, employee: dict[str, Any], door_id: str) -> bool:
        allowed_doors = employee.get("allowed_doors", [])

        if isinstance(allowed_doors, dict):
            door_config = allowed_doors.get(door_id)
            if isinstance(door_config, dict):
                return bool(door_config.get("allowed", True))
            return bool(door_config)

        if isinstance(allowed_doors, (list, tuple, set)):
            return door_id in {str(item) for item in allowed_doors}

        if isinstance(allowed_doors, str):
            return allowed_doors == door_id

        return False

    def save_attendance(self, employee: dict[str, Any], door_id: str, uid: str) -> None:
        employee_id = str(employee["employee_id"])
        employee_name = self.get_employee_name(employee)
        now = datetime.now().astimezone()
        date_key = now.date().isoformat()
        iso_timestamp = now.isoformat()
        unix_timestamp = int(now.timestamp())

        attendance_ref = db.reference(f"/attendance/{employee_id}/{date_key}")

        try:
            existing_record = attendance_ref.get() or {}
            if existing_record:
                updated_total = int(existing_record.get("total_scans", 1)) + 1
                attendance_ref.update(
                    {
                        "employee_id": employee_id,
                        "employee_name": employee_name,
                        "role": employee.get("role"),
                        "door_id": door_id,
                        "uid": self.normalize_uid(uid),
                        "date": date_key,
                        "last_scan_at": iso_timestamp,
                        "last_scan_unix": unix_timestamp,
                        "status": "present",
                        "total_scans": updated_total,
                    }
                )
            else:
                attendance_ref.set(
                    {
                        "employee_id": employee_id,
                        "employee_name": employee_name,
                        "role": employee.get("role"),
                        "door_id": door_id,
                        "uid": self.normalize_uid(uid),
                        "date": date_key,
                        "check_in_time": iso_timestamp,
                        "first_scan_at": iso_timestamp,
                        "last_scan_at": iso_timestamp,
                        "last_scan_unix": unix_timestamp,
                        "status": "present",
                        "total_scans": 1,
                    }
                )
        except Exception as exc:
            raise FirebaseServiceError(
                f"Failed to save attendance for employee {employee_id}."
            ) from exc

    def save_access_log(
        self,
        uid: str,
        door_id: str,
        status: str,
        message: str,
        reason: str,
        employee: Optional[dict[str, Any]] = None,
    ) -> None:
        now = datetime.now().astimezone()
        payload = {
            "uid": self.normalize_uid(uid),
            "door_id": door_id,
            "status": status,
            "success": status == "granted",
            "reason": reason,
            "message": message,
            "timestamp": now.isoformat(),
            "timestamp_unix": int(now.timestamp()),
            "employee_id": employee.get("employee_id") if employee else None,
            "employee_name": self.get_employee_name(employee) if employee else None,
            "role": employee.get("role") if employee else None,
        }

        try:
            db.reference("/access_logs").push(payload)
        except Exception as exc:
            raise FirebaseServiceError("Failed to write access log to Firebase.") from exc

    def get_employee_name(self, employee: Optional[dict[str, Any]]) -> str:
        if not employee:
            return "Unknown Employee"

        for field in self.NAME_FIELD_CANDIDATES:
            value = employee.get(field)
            if value:
                return str(value)

        employee_id = employee.get("employee_id", "unknown")
        return f"Employee {employee_id}"

    @staticmethod
    def normalize_uid(uid: Any) -> str:
        raw_value = "" if uid is None else str(uid)
        return "".join(character for character in raw_value.upper() if character.isalnum())

    def _initialize_app(self) -> None:
        if not self.database_url:
            raise FirebaseServiceError("Firebase database URL is required.")

        if not self.credentials_path:
            raise FirebaseServiceError("Firebase credentials path is required.")

        if not os.path.isfile(self.credentials_path):
            raise FirebaseServiceError(
                f"Firebase credentials file was not found: {self.credentials_path}"
            )

        try:
            firebase_admin.get_app()
            return
        except ValueError:
            pass

        try:
            credential = credentials.Certificate(self.credentials_path)
            firebase_admin.initialize_app(
                credential,
                {"databaseURL": self.database_url},
            )
        except Exception as exc:
            raise FirebaseServiceError("Failed to initialize Firebase Admin SDK.") from exc

    def _iter_employee_records(
        self, employees: Any
    ) -> Iterable[tuple[str, dict[str, Any]]]:
        if isinstance(employees, dict):
            for employee_id, employee in employees.items():
                if isinstance(employee, dict):
                    yield str(employee_id), employee
            return

        if isinstance(employees, list):
            for index, employee in enumerate(employees):
                if isinstance(employee, dict):
                    employee_id = employee.get("employee_id", index)
                    yield str(employee_id), employee
            return

        raise FirebaseServiceError(
            "Unexpected /employees structure. Expected a JSON object or array."
        )

    def _extract_uid(self, employee: dict[str, Any]) -> Optional[str]:
        for field in self.UID_FIELD_CANDIDATES:
            value = employee.get(field)
            if value:
                return str(value)
        return None
