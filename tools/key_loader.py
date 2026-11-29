"""Secure loader for the Raqeem Gym license-signing private key.

The private key must NEVER be stored inside the repository. Set
RAQEEM_PRIVATE_KEY_PATH to the .pem file, or keep it at the default
location under your user profile.
"""

import os
from pathlib import Path

DEFAULT_KEY_PATH = (
    Path.home() / "Documents" / "RaqeemKeys" / "gym" / "private_key.pem"
)


class PrivateKeyNotFound(FileNotFoundError):
    pass


def load_private_key_pem() -> bytes:
    raw = os.environ.get("RAQEEM_PRIVATE_KEY")
    if raw:
        data = raw.encode("utf-8")
    else:
        path = Path(
            os.environ.get("RAQEEM_PRIVATE_KEY_PATH", str(DEFAULT_KEY_PATH))
        ).expanduser()
        if not path.exists():
            raise PrivateKeyNotFound(
                "لم يتم العثور على مفتاح التوقيع الخاص.\n"
                f"المسار المتوقع: {path}\n"
                "أو عيّن المتغير RAQEEM_PRIVATE_KEY_PATH / RAQEEM_PRIVATE_KEY."
            )
        data = path.read_bytes()

    if b"BEGIN PRIVATE KEY" not in data and b"BEGIN RSA PRIVATE KEY" not in data:
        raise PrivateKeyNotFound("ملف المفتاح لا يحتوي على مفتاح خاص صالح.")
    return data
