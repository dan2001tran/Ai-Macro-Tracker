#!/usr/bin/env python3
"""Write the App Store Connect API key from $ASC_PRIVATE_KEY to the path in argv[1].

GitHub secret boxes make it easy to paste a .p8 file in a shape xcodebuild rejects
("invalidPEMDocument"): Windows line endings, literal \\n, quotes, lines joined by
spaces, base64 of the whole file, or only the body without BEGIN/END lines. Rebuild a
clean PEM from any of those, check it decodes, and never print the key itself.
"""
import base64
import binascii
import os
import re
import subprocess
import sys


def fail(reason):
    print(
        f"::error title=App Store Connect key unreadable::APP_STORE_CONNECT_PRIVATE_KEY {reason}. "
        "Paste the whole AuthKey_XXXXXXXXXX.p8 file, BEGIN and END lines included (docs/testflight.md)."
    )
    sys.exit(1)


def b64decode(text):
    try:
        return base64.b64decode(re.sub(r"\s", "", text), validate=True)
    except (binascii.Error, ValueError):
        return None


raw = os.environ.get("ASC_PRIVATE_KEY", "")
fixes = []

text = raw.replace("\r", "")
if text != raw:
    fixes.append("removed carriage returns")
if "\\n" in text:
    text = text.replace("\\n", "\n")
    fixes.append("turned literal \\n into line breaks")
stripped = text.strip().strip("\"'").strip()
if stripped != text:
    fixes.append("trimmed surrounding quotes or spaces")
text = stripped

if not text:
    fail("is empty")

if "-----BEGIN" not in text:
    decoded = b64decode(text)
    if decoded and b"-----BEGIN" in decoded:
        text = decoded.decode("ascii", "replace").replace("\r", "")
        fixes.append("decoded a base64-encoded file")
    elif decoded and decoded[:1] == b"\x30":
        text = f"-----BEGIN PRIVATE KEY-----\n{text}\n-----END PRIVATE KEY-----"
        fixes.append("added the BEGIN and END lines")

match = re.search(r"-----BEGIN ([A-Z ]+)-----(.*?)-----END \1-----", text, re.S)
if not match:
    fail("has no matching BEGIN and END lines")
label, body = match.group(1), re.sub(r"\s", "", match.group(2))
if "PRIVATE KEY" not in label:
    fail(f"holds a {label.lower()}, not the private key")

der = b64decode(body)
if not der or der[:1] != b"\x30":
    fail("has BEGIN and END lines, but the text between them isn't a key")

pem = f"-----BEGIN {label}-----\n"
pem += "\n".join(body[i : i + 64] for i in range(0, len(body), 64))
pem += f"\n-----END {label}-----\n"
if pem.strip() != text.strip():
    fixes.append("rewrapped the key lines")

path = sys.argv[1]
os.makedirs(os.path.dirname(path), exist_ok=True)
fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
with os.fdopen(fd, "w") as f:
    f.write(pem)

# A cut-off key can still decode and start like one; let openssl parse it for real.
check = subprocess.run(["openssl", "pkey", "-in", path, "-noout"], capture_output=True)
if check.returncode != 0:
    os.remove(path)
    fail("looks like a key but openssl can't read it, so it is probably cut off or edited")

print("Wrote the API key file" + (f" ({', '.join(fixes)})" if fixes else "") + ".")
