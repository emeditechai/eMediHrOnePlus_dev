"""ConnectionStrings:DefaultConnection of src/eMediHROne.Api/appsettings.json for the repo's tools, with ENC: values decrypted.

ENC: values are AES-256-GCM, laid out and keyed exactly as src/eMediHROne.Shared/Security/ConnectionStringCrypto.cs (same key as ecare360plus)
(base64 of nonce(12) + tag(16) + ciphertext, built-in key). Keep the two in step.
"""
import base64
import json
import os

PREFIX = "ENC:"
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))

_KEY = bytes([
    0xcb, 0x13, 0xfb, 0x07, 0x3c, 0x9f, 0x48, 0x3d, 0x72, 0x9c, 0x0b, 0x99, 0x69, 0xf6, 0xbf, 0x37,
    0x28, 0xc8, 0x22, 0x22, 0x0b, 0xd1, 0xf4, 0xab, 0x64, 0x03, 0x34, 0x20, 0x1c, 0x2c, 0x19, 0xb8,
])


def decrypt(value):
    try:
        from cryptography.hazmat.primitives.ciphers.aead import AESGCM
    except ImportError:
        raise SystemExit("The connection string is encrypted (ENC:). Install the decryption package: "
                         "pip3 install -r Tools/datadictionary/requirements.txt")
    raw = base64.b64decode(value[len(PREFIX):].strip())
    nonce, tag, cipher = raw[:12], raw[12:28], raw[28:]
    return AESGCM(_KEY).decrypt(nonce, cipher + tag, None).decode("utf-8")


def default_connection():
    """appsettings.Local.json (git-ignored, holds the real value) first, then appsettings.json."""
    cs = ""
    for name in ("appsettings.Local.json", "appsettings.json"):
        path = os.path.join(ROOT, "src", "eMediHROne.Api", name)
        if os.path.exists(path):
            with open(path, encoding="utf-8-sig") as f:
                cs = json.load(f).get("ConnectionStrings", {}).get("DefaultConnection") or ""
            if cs:
                break
    if not cs:
        raise SystemExit("No connection string: put ConnectionStrings:DefaultConnection in src/eMediHROne.Api/appsettings.Local.json")
    return decrypt(cs) if cs.startswith(PREFIX) else cs


def encrypt(plain):
    import os as _os
    from cryptography.hazmat.primitives.ciphers.aead import AESGCM
    nonce = _os.urandom(12)
    sealed = AESGCM(_KEY).encrypt(nonce, plain.encode("utf-8"), None)
    cipher, tag = sealed[:-16], sealed[-16:]
    return PREFIX + base64.b64encode(nonce + tag + cipher).decode("ascii")


def parse(cs):
    """Connection string -> dict(server, port, database, user, password) for pymssql."""
    parts = {}
    for kv in cs.split(";"):
        if "=" in kv:
            k, v = kv.split("=", 1)
            parts[k.strip().lower()] = v.strip()
    server = (parts.get("server") or parts.get("data source") or parts.get("addr") or "").replace("tcp:", "")
    host, _, port = server.partition(",")
    return dict(server=host, port=int(port or 1433),
                database=parts.get("database") or parts.get("initial catalog"),
                user=parts.get("user id") or parts.get("uid") or parts.get("user"),
                password=parts.get("password") or parts.get("pwd"))
