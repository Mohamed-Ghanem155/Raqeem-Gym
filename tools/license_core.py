"""Shared license payload + signing helpers for the Raqeem Gym keygen tools.

Every license MUST carry the `app` claim. The Flutter app rejects any token
whose `app` is missing or different from `gym`, so a payload built anywhere
else in the codebase (CLI, GUI, tests) must go through this module.

The public key is not duplicated here: it is read from the app source so the
keygen and the application can never drift apart again.
"""

from __future__ import annotations

import datetime
import re
import uuid
from pathlib import Path

import jwt

APP_ID = "gym"
TIERS = ("standard", "premium")

_REPO_ROOT = Path(__file__).resolve().parent.parent


class LicenseError(Exception):
    pass


def build_payload(
    machine_id: str,
    days_valid: int,
    client_name: str = "",
    tier: str = "premium",
    now: datetime.datetime | None = None,
) -> dict:
    clean_id = machine_id.strip().upper()
    if not clean_id:
        raise LicenseError("Machine ID cannot be empty.")
    if days_valid <= 0:
        raise LicenseError("License duration must be at least one day.")

    clean_tier = tier.strip().lower()
    if clean_tier == "pro":
        clean_tier = "premium"
    if clean_tier not in TIERS:
        raise LicenseError(f"Unknown tier '{tier}'. Use standard or premium.")

    now_utc = now or datetime.datetime.now(datetime.timezone.utc)
    expiry = now_utc + datetime.timedelta(days=days_valid)
    return {
        "app": APP_ID,
        "machine_id": clean_id,
        "mid": clean_id,
        "client": client_name.strip(),
        "tier": clean_tier,
        "plan": "pro" if clean_tier == "premium" else "standard",
        "exp": int(expiry.timestamp()),
        "iat": int(now_utc.timestamp()),
        "jti": uuid.uuid4().hex,
    }


def sign_payload(payload: dict, private_key_pem: bytes | str) -> str:
    if payload.get("app") != APP_ID:
        raise LicenseError("Refusing to sign a payload without the gym app claim.")
    return jwt.encode(payload, private_key_pem, algorithm="RS256")


def generate_license(
    private_key_pem: bytes | str,
    machine_id: str,
    days_valid: int,
    client_name: str = "",
    tier: str = "premium",
) -> str:
    return sign_payload(
        build_payload(machine_id, days_valid, client_name, tier), private_key_pem
    )


def app_public_key_pem(repo_root: Path | None = None) -> str:
    """Extract the RSA public key embedded in licensing_service.dart."""
    root = repo_root or _REPO_ROOT
    source = (root / "lib" / "core" / "services" / "licensing_service.dart").read_text(
        encoding="utf-8"
    )
    match = re.search(
        r"publicKeyPem(?:Default)?\s*=\s*'''(-----BEGIN PUBLIC KEY-----.*?-----END PUBLIC KEY-----)'''",
        source,
        re.S,
    )
    if not match:
        raise LicenseError(
            "Could not find publicKeyPem/publicKeyPemDefault in licensing_service.dart"
        )
    return match.group(1).strip()


def verify_license(
    token: str,
    machine_id: str | None = None,
    public_key_pem: str | None = None,
) -> dict:
    """Verify a license exactly the way the app does (signature + app + machine)."""
    key = public_key_pem or app_public_key_pem()
    try:
        payload = jwt.decode(
            token,
            key,
            algorithms=["RS256"],
            options={"verify_exp": False},
        )
    except jwt.InvalidTokenError as error:
        raise LicenseError(f"Invalid signature: {error}") from error

    if payload.get("app") != APP_ID:
        raise LicenseError(
            "Token is bound to a different app "
            f"(app={payload.get('app')!r}, expected {APP_ID!r})."
        )
    if machine_id and str(payload.get("machine_id", "")).upper() != machine_id.strip().upper():
        raise LicenseError("Token belongs to a different machine.")
    if str(payload.get("tier", "")).lower() not in TIERS:
        raise LicenseError("Token has an unknown tier.")
    return payload
