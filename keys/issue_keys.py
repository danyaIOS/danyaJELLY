#!/usr/bin/env python3
"""Issue Jelly license keys from keys/requests.txt.

Request line format:  id|days|device_code|note
  days        1, 7, 30 or 0 (forever)
  device_code 8 hex chars (first 4 bytes of SHA256(identifierForVendor)), empty = universal key

Issued line format:   id|KEY|days|device_or_any
Keys are HMAC-SHA256 signed (truncated to 6 bytes) and base32 encoded; the app
verifies them with the same secret in Jelly/Core/LicenseManager.swift.
"""
import base64
import hashlib
import hmac
import pathlib

SECRET = b"Jelly-Key-Secret-2026-danyaJELLY-9f3c7a1e5b2d4c6f"

root = pathlib.Path("keys")
req_path = root / "requests.txt"
issued_path = root / "issued.txt"


def make_key(days: int, device_code: str) -> str:
    if days not in (0, 1, 7, 30):
        raise SystemExit(f"bad days value: {days}")
    if device_code:
        device_code = device_code.upper()
        if len(device_code) != 8 or any(c not in "0123456789ABCDEF" for c in device_code):
            raise SystemExit(f"bad device code: {device_code}")
        device = bytes.fromhex(device_code)
    else:
        device = b"\x00\x00\x00\x00"
    payload = bytes([0x4A, days]) + device
    signature = hmac.new(SECRET, payload, hashlib.sha256).digest()[:6]
    token = base64.b32encode(payload + signature).decode("ascii").rstrip("=")
    return "JELLY-" + "-".join(token[i:i + 4] for i in range(0, len(token), 4))


def main() -> None:
    issued_path.touch(exist_ok=True)
    existing = [line.strip() for line in issued_path.read_text(encoding="utf-8").splitlines() if line.strip()]
    known_ids = {line.split("|")[0] for line in existing}
    new_lines = []

    if req_path.exists():
        for raw in req_path.read_text(encoding="utf-8").splitlines():
            line = raw.strip()
            if not line or line.startswith("#"):
                continue
            parts = [p.strip() for p in line.split("|")]
            if len(parts) < 2:
                raise SystemExit(f"bad request line: {line}")
            rid = parts[0]
            days = int(parts[1])
            code = parts[2] if len(parts) > 2 else ""
            if rid in known_ids:
                continue
            key = make_key(days, code)
            new_lines.append(f"{rid}|{key}|{days}|{code.upper() or 'any'}")
            known_ids.add(rid)

    if new_lines:
        with issued_path.open("a", encoding="utf-8") as handle:
            for line in new_lines:
                handle.write(line + "\n")
        print("\n".join(new_lines))
    else:
        print("no new keys")


if __name__ == "__main__":
    main()
