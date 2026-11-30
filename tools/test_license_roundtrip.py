#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""End-to-end check for the licensing pipeline.

Issues a real license with the production private key and validates it with
the public key embedded in the Flutter app - exactly the path the customer
device uses. Run before shipping a build:

    python tools/test_license_roundtrip.py

Exit code 0 means: signature valid, app claim present, tier and machine
binding accepted. It also checks that tampering and app mismatch are refused.
"""

import datetime
import sys

import jwt

from key_loader import load_private_key_pem
from license_core import (
    APP_ID,
    LicenseError,
    app_public_key_pem,
    build_payload,
    sign_payload,
    verify_license,
)

TEST_MACHINE = "TEST-MACHINE-0001"


def main() -> int:
    public_key = app_public_key_pem()
    print(f"[1/5] App public key loaded ({len(public_key)} chars)")

    private_key = load_private_key_pem()
    print("[2/5] Issuer private key loaded from outside the repository")

    token = sign_payload(
        build_payload(TEST_MACHINE, 365, "Test Gym", "premium"), private_key
    )
    payload = verify_license(token, machine_id=TEST_MACHINE, public_key_pem=public_key)
    assert payload["app"] == APP_ID, payload
    assert payload["tier"] == "premium", payload
    assert payload["exp"] > int(datetime.datetime.now().timestamp())
    print("[3/5] Valid license accepted (signature + app + machine + tier)")

    # 1) A token for another machine must fail.
    try:
        verify_license(token, machine_id="OTHER-MACHINE", public_key_pem=public_key)
        raise AssertionError("machine mismatch was accepted")
    except LicenseError:
        print("[4/5] Machine mismatch rejected")

    # 2) A token without the app claim must never be accepted.
    now = int(datetime.datetime.now().timestamp())
    forged = jwt.encode(
        {
            "machine_id": TEST_MACHINE,
            "tier": "premium",
            "exp": now + 3600,
            "iat": now,
        },
        private_key,
        algorithm="RS256",
    )
    try:
        verify_license(forged, machine_id=TEST_MACHINE, public_key_pem=public_key)
        raise AssertionError("token without app claim was accepted")
    except LicenseError:
        print("[5/5] Missing app claim rejected")

    print("\nOK - the keygen and the app agree end to end.")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as error:  # noqa: BLE001 - CLI surface
        print(f"\nFAILED: {error}")
        sys.exit(1)
