#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
===============================================================
  MG-Raqeem Gym / Captain Gym - Master Licensing Keygen (CLI)
  RSA-2048 Asymmetric RS256 License Generator
===============================================================

كل ترخيص يُوقّع هنا يحمل حقل app=gym ويُتحقق منه تلقائياً بنفس
المفتاح العام المضمّن في التطبيق قبل عرضه، حتى لا يتكرر خطأ إصدار
ترخيص يرفضه التطبيق.
"""

import argparse
import datetime
import sys

try:
    import jwt  # noqa: F401  (required by license_core)
except ImportError:
    print("[ERROR] 'pyjwt' is required. Run: pip install pyjwt cryptography")
    sys.exit(1)

try:
    from key_loader import load_private_key_pem, PrivateKeyNotFound
except ImportError as error:
    print(f"[ERROR] {error}")
    sys.exit(1)

try:
    from license_core import (
        LicenseError,
        build_payload,
        sign_payload,
        verify_license,
    )
except ImportError as error:
    print(f"[ERROR] {error}")
    sys.exit(1)


def _issue(machine_id: str, days: int, client_name: str, tier: str) -> str:
    private_key = load_private_key_pem()
    payload = build_payload(machine_id, days, client_name, tier)
    token = sign_payload(payload, private_key)
    # تحقق طرف لطرف: نفس المسار الذي يستخدمه التطبيق (توقيع + app + الجهاز).
    verify_license(token, machine_id=machine_id)
    return token


def main(argv=None):
    parser = argparse.ArgumentParser(
        description="Generate a Raqeem Gym RS256 license bound to a machine.",
    )
    parser.add_argument("--machine", help="Client machine ID (skip the prompt).")
    parser.add_argument("--days", type=int, help="Validity in days (skip the prompt).")
    parser.add_argument("--client", default="", help="Gym / client name.")
    parser.add_argument(
        "--tier",
        default=None,
        choices=["premium", "standard", "pro"],
        help="License tier (skip the prompt).",
    )
    args = parser.parse_args(argv)

    print("=" * 65)
    print("    MG-Raqeem Gym - Master License Keygen (RSA-2048 RS256)")
    print("=" * 65)

    machine_id = (args.machine or "").strip()
    if not machine_id:
        machine_id = input("\n[1] Enter Client Machine ID: ").strip()
    if not machine_id:
        print("[!] Error: Machine ID cannot be empty.")
        return 1

    client_name = args.client.strip()
    if not args.client:
        client_name = input("[2] Enter Gym / Client Name (optional): ").strip()

    tier = args.tier
    if not tier:
        print("\nSelect License Tier:")
        print("  1) Premium PRO (الباقة الاحترافية الشاملة - Default)")
        print("  2) Standard (الباقة العادية الأساسية)")
        tier_choice = input("Choice [1-2, default 1]: ").strip()
        tier = "standard" if tier_choice == "2" else "premium"
    if tier == "pro":
        tier = "premium"

    days = args.days
    if not days:
        print("\nSelect Validity Period:")
        print("  1) 30 Days (Trial)")
        print("  2) 90 Days (Quarterly)")
        print("  3) 180 Days (Semi-Annual)")
        print("  4) 365 Days (1 Year - Default)")
        print("  5) 730 Days (2 Years)")
        print("  6) 3650 Days (Lifetime - 10 Years)")
        print("  7) Custom Days")

        choice = input("Choice [1-7, default 4]: ").strip()
        days_map = {"1": 30, "2": 90, "3": 180, "4": 365, "5": 730, "6": 3650}
        if choice in days_map:
            days = days_map[choice]
        elif choice == "7":
            try:
                days = int(input("Enter number of days: ").strip())
            except ValueError:
                days = 365
        else:
            days = 365

    try:
        token = _issue(machine_id, days, client_name, tier)
    except PrivateKeyNotFound as error:
        print(f"[ERROR] {error}")
        return 1
    except LicenseError as error:
        print(f"[ERROR] {error}")
        return 1

    expiry_date = datetime.datetime.now() + datetime.timedelta(days=days)

    print("\n" + "=" * 65)
    print(" [SUCCESS] License Generated and Verified Successfully!")
    print(f" - Target Machine ID: {machine_id.upper()}")
    print(f" - Tier:              {tier}")
    print(f" - Validity Period:   {days} Days")
    print(f" - Expiration Date:   {expiry_date.strftime('%Y-%m-%d')}")
    print("=" * 65)
    print("\n--- COPY THE TOKEN BELOW AND SEND IT TO CLIENT ---\n")
    print(token)
    print("\n" + "=" * 65)
    return 0


if __name__ == "__main__":
    sys.exit(main())
