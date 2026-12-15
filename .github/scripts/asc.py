#!/usr/bin/env python3
"""Ask App Store Connect about the app, so the TestFlight workflow can say plainly what is
missing instead of xcodebuild's "Error Downloading App Information". Never prints the key.

  asc.py app BUNDLE_ID                  fail unless the bundle ID and app record exist
  asc.py build BUNDLE_ID NUMBER [WAIT]  wait up to WAIT seconds for that build to show up

Env: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH (written by write-asc-key.py).
"""
import base64
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

API = "https://api.appstoreconnect.apple.com/v1/"
SETUP = "See docs/testflight.md, step 3."


def b64url(data):
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def der_to_raw(sig):
    # openssl gives an ASN.1 SEQUENCE of two INTEGERs; a JWT wants r || s, 32 bytes each.
    assert sig[0] == 0x30
    i = 3 if sig[1] & 0x80 else 2
    out = b""
    for _ in range(2):
        assert sig[i] == 0x02
        n = sig[i + 1]
        out += sig[i + 2 : i + 2 + n].lstrip(b"\x00").rjust(32, b"\x00")
        i += 2 + n
    return out


def token():
    now = int(time.time())
    header = {"alg": "ES256", "kid": os.environ["ASC_KEY_ID"], "typ": "JWT"}
    claims = {"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"}
    signing_input = f"{b64url(json.dumps(header).encode())}.{b64url(json.dumps(claims).encode())}"
    sig = subprocess.run(
        ["openssl", "dgst", "-sha256", "-sign", os.environ["ASC_KEY_PATH"]],
        input=signing_input.encode(), capture_output=True, check=True,
    ).stdout
    return f"{signing_input}.{b64url(der_to_raw(sig))}"


def get(path, **query):
    url = API + path + ("?" + urllib.parse.urlencode(query) if query else "")
    req = urllib.request.Request(url, headers={"Authorization": f"Bearer {token()}"})
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            return json.load(resp)["data"]
    except urllib.error.HTTPError as e:
        if e.code == 401:
            fail("App Store Connect rejected the API key (401). Check that APP_STORE_CONNECT_KEY_ID "
                 "and APP_STORE_CONNECT_ISSUER_ID belong to the same key as the .p8.")
        if e.code == 403:
            fail("The API key isn't allowed to read apps (403). Give it the Admin role.")
        raise


def fail(message):
    print(f"::error title=App Store Connect::{message}")
    sys.exit(1)


def find_app(bundle_id):
    apps = get("apps", **{"filter[bundleId]": bundle_id, "fields[apps]": "name,bundleId"})
    return next((a for a in apps if a["attributes"]["bundleId"] == bundle_id), None)


def check_app(bundle_id):
    app = find_app(bundle_id)
    if app:
        print(f"App record found: {app['attributes']['name']} ({bundle_id}).")
        return
    ids = get("bundleIds", **{"filter[identifier]": bundle_id, "fields[bundleIds]": "identifier"})
    registered = any(b["attributes"]["identifier"] == bundle_id for b in ids)
    first = ("The bundle ID is registered, so pick it in the Bundle ID list."
             if registered else "The bundle ID isn't registered yet either; register it first.")
    fail(f"App Store Connect has no app for {bundle_id}, so there is nowhere to upload. "
         f"Create it under Apps, then New App. {first} {SETUP}")


def wait_for_build(bundle_id, number, wait):
    app = find_app(bundle_id) or fail(f"App Store Connect has no app for {bundle_id}. {SETUP}")
    deadline = time.time() + wait
    while True:
        builds = get("builds", **{"filter[app]": app["id"], "filter[version]": number,
                                  "fields[builds]": "version,processingState"})
        if builds:
            state = builds[0]["attributes"]["processingState"]
            print(f"::notice title=TestFlight::Build {number} is in App Store Connect ({state}). "
                  "Apple emails the testers when processing finishes.")
            return
        if time.time() > deadline:
            print(f"::warning title=TestFlight::Build {number} uploaded but isn't listed in App Store "
                  f"Connect after {wait} seconds. It may still appear; check TestFlight there.")
            return
        time.sleep(20)


def main():
    if len(sys.argv) < 3 or sys.argv[1] not in ("app", "build"):
        sys.exit(__doc__)
    cmd, bundle = sys.argv[1], sys.argv[2]
    try:
        if cmd == "app":
            check_app(bundle)
        else:
            wait_for_build(bundle, sys.argv[3], int(sys.argv[4]) if len(sys.argv) > 4 else 300)
    except KeyError as e:
        fail(f"{e.args[0]} isn't set.")
    except subprocess.CalledProcessError:
        fail("openssl couldn't sign the API token with the key file.")
    except urllib.error.HTTPError as e:
        fail(f"The App Store Connect API answered {e.code} {e.reason}.")
    except (urllib.error.URLError, TimeoutError, OSError) as e:
        fail(f"Couldn't reach the App Store Connect API ({e}).")
    except (ValueError, IndexError):
        fail("The App Store Connect API sent a reply this script doesn't understand.")


if __name__ == "__main__":
    main()
