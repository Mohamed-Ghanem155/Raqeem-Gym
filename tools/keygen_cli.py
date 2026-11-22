#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
===============================================================
  MG-Raqeem Gym / Captain Gym - Master Licensing Keygen (CLI)
  RSA-2048 Asymmetric RS256 License Generator
===============================================================
"""

import sys
import datetime
try:
    import jwt
except ImportError:
    print("[ERROR] 'pyjwt' is required. Run: pip install pyjwt cryptography")
    sys.exit(1)

PRIVATE_KEY_PEM = b'''
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
***REMOVED***
'''

def generate_license(machine_id: str, days_valid: int, client_name: str = "", tier: str = "premium") -> str:
    clean_id = machine_id.strip().upper()
    expiry = datetime.datetime.now(datetime.timezone.utc) + datetime.timedelta(days=days_valid)
    
    payload = {
        'machine_id': clean_id,
        'client': client_name.strip(),
        'tier': tier.strip().lower(),
        'exp': int(expiry.timestamp()),
        'iat': int(datetime.datetime.now(datetime.timezone.utc).timestamp()),
    }
    
    token = jwt.encode(payload, PRIVATE_KEY_PEM, algorithm='RS256')
    return token

def main():
    print("=" * 65)
    print("    MG-Raqeem Gym - Master License Keygen (RSA-2048 RS256)")
    print("=" * 65)
    
    machine_id = input("\n[1] Enter Client Machine ID: ").strip()
    if not machine_id:
        print("[!] Error: Machine ID cannot be empty.")
        return
        
    client_name = input("[2] Enter Gym / Client Name (optional): ").strip()
    
    print("\nSelect License Tier:")
    print("  1) Premium PRO (الباقة الاحترافية الشاملة - Default)")
    print("  2) Standard (الباقة العادية الأساسية)")
    tier_choice = input("Choice [1-2, default 1]: ").strip()
    tier = "standard" if tier_choice == "2" else "premium"
    
    print("\nSelect Validity Period:")
    print("  1) 30 Days (Trial)")
    print("  2) 90 Days (Quarterly)")
    print("  3) 180 Days (Semi-Annual)")
    print("  4) 365 Days (1 Year - Default)")
    print("  5) 730 Days (2 Years)")
    print("  6) 3650 Days (Lifetime - 10 Years)")
    print("  7) Custom Days")
    
    choice = input("Choice [1-7, default 4]: ").strip()
    
    days_map = {
        '1': 30,
        '2': 90,
        '3': 180,
        '4': 365,
        '5': 730,
        '6': 3650,
    }
    
    if choice in days_map:
        days = days_map[choice]
    elif choice == '7':
        try:
            days = int(input("Enter number of days: ").strip())
        except ValueError:
            days = 365
    else:
        days = 365

    token = generate_license(machine_id, days, client_name, tier)
    expiry_date = datetime.datetime.now() + datetime.timedelta(days=days)
    
    print("\n" + "=" * 65)
    print(f" [SUCCESS] License Generated Successfully!")
    print(f" - Target Machine ID: {machine_id.upper()}")
    print(f" - Validity Period:   {days} Days")
    print(f" - Expiration Date:   {expiry_date.strftime('%Y-%m-%d')}")
    print("=" * 65)
    print("\n--- COPY THE TOKEN BELOW AND SEND IT TO CLIENT ---\n")
    print(token)
    print("\n" + "=" * 65)

if __name__ == '__main__':
    main()
