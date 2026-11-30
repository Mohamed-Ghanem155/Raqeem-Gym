"""Secure loader for the Raqeem license-signing private key.

The private key must NEVER be stored inside the repository. The gym app now
shares the unified Raqeem issuer key, so the loader prefers that key. Set
RAQEEM_PRIVATE_KEY_PATH to the .pem file, or keep it at the default
location under the user profile.
"""

import os
from pathlib import Path

_KEY_ROOT = Path.home() / "Documents" / "RaqeemKeys"
DEFAULT_KEY_PATHS = (
    _KEY_ROOT / "unified" / "private.pem",
    _KEY_ROOT / "gym" / "private.pem",
)
DEFAULT_KEY_PATH = DEFAULT_KEY_PATHS[0]


class PrivateKeyNotFound(FileNotFoundError):
    pass


def load_private_key_pem() -> bytes:
    raw = os.environ.get("RAQEEM_PRIVATE_KEY")
    if raw:
        data = raw.encode("utf-8")
    else:
        configured = os.environ.get("RAQEEM_PRIVATE_KEY_PATH")
        candidates = (
            [Path(configured).expanduser()]
            if configured
            else list(DEFAULT_KEY_PATHS)
        )
        path = next((p for p in candidates if p.exists()), None)
        if path is None:
            raise PrivateKeyNotFound(
                "لم يتم العثور على مفتاح التوقيع الخاص.\n"
                "المسارات المتوقعة:\n"
                + "\n".join(f" - {p}" for p in candidates)
                + "\nأو عيّن المتغير RAQEEM_PRIVATE_KEY_PATH / RAQEEM_PRIVATE_KEY."
            )
        data = path.read_bytes()

    if b"BEGIN PRIVATE KEY" not in data and b"BEGIN RSA PRIVATE KEY" not in data:
        raise PrivateKeyNotFound("ملف المفتاح لا يحتوي على مفتاح خاص صالح.")
    return data
