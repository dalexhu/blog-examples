"""Plays the administrator and the caller. Every line is checked; a surprise ends the run with exit code 1."""
import base64
import hashlib
import json
import os
import secrets
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey

import signing
import store

API = "http://localhost:8000"
ISSUER = os.environ["ISSUER"]
KEYCLOAK = ISSUER.split("/realms/")[0]
SAVED_TOKEN = "/tmp/demo-token.json"


def http(method, url, headers=None, body=None):
    request = urllib.request.Request(url, data=body, headers=headers or {}, method=method)
    try:
        with urllib.request.urlopen(request, timeout=5) as response:
            return response.status, response.read()
    except urllib.error.HTTPError as error:
        return error.code, error.read()
    except OSError:
        return 0, b""   # nobody answered


def expect(text, actual, wanted):
    print(f"  {text:<62} {actual}")
    if actual != wanted:
        sys.exit(f"  expected {wanted}")


def section(title):
    print(f"\n{title}")


def with_bearer(value, method="GET", target="/reports", body=None):
    return http(method, API + target, {"Authorization": "Bearer " + value}, body)[0]


def sign(private_key, key_id, method, target, body=b"", timestamp=None):
    timestamp, nonce = timestamp or int(time.time()), secrets.token_hex(16)
    signature = private_key.sign(signing.message(key_id, method, target, body, timestamp, nonce))
    return {"X-Key-Id": key_id, "X-Timestamp": str(timestamp), "X-Nonce": nonce,
            "X-Signature": base64.b64encode(signature).decode()}


def way_1():
    section("Way 1: a bearer key, checked against a table of hashes")
    old_id, old = store.issue_bearer("report-bot", ["reports:read"])
    expect("call with the key", with_bearer(old), 200)
    expect("wrong scope: POST with a read-only key", with_bearer(old, "POST", body=b"{}"), 403)
    stored = store.find_live(old_id, "BEARER")["secret_hash"]
    expect("the stored hash used as the key", with_bearer(f"demo.{old_id}.{stored}"), 401)
    expect("a copied key, on another URL", with_bearer(old, target="/reports?all=1"), 200)
    _, writer = store.issue_bearer("report-bot", ["reports:write"])
    expect("a copied key, with the caller's body", with_bearer(writer, "POST", body=b'{"month": "2026-01"}'), 200)
    expect("a copied key, with another body", with_bearer(writer, "POST", body=b'{"month": "2099-01"}'), 200)
    new_id, new = store.issue_bearer("report-bot", ["reports:read"])
    expect("rotation: the old key still works", with_bearer(old), 200)
    expect("rotation: the new key works too", with_bearer(new), 200)
    store.revoke(old_id)
    expect("old key, right after revoking it", with_bearer(old), 401)
    expect("new key", with_bearer(new), 200)


def way_2():
    section("Way 2: a signed request, checked with a public key")
    private_key = Ed25519PrivateKey.generate()   # on the caller's machine
    key_id = store.register_public_key("report-bot", private_key.public_key().public_bytes_raw(),
                                       ["reports:read", "reports:write"])
    body = b'{"month": "2026-01"}'
    headers = sign(private_key, key_id, "POST", "/reports", body)
    expect("signed POST", http("POST", API + "/reports", headers, body)[0], 200)
    expect("the same request sent again (nonce already used)", http("POST", API + "/reports", headers, body)[0], 401)
    fresh = sign(private_key, key_id, "POST", "/reports", body)
    expect("a copied signature with another body", http("POST", API + "/reports", fresh, b'{"month": "2099-01"}')[0], 401)
    expect("a copied signature on another URL", http("POST", API + "/reports?all=1", fresh, body)[0], 401)
    late = sign(private_key, key_id, "GET", "/reports", timestamp=int(time.time()) - 120)
    expect("clock two minutes out", http("GET", API + "/reports", late)[0], 401)

    read_id = store.register_public_key("report-bot", private_key.public_key().public_bytes_raw(), ["reports:read"])
    headers = sign(private_key, read_id, "POST", "/reports", body)
    expect("wrong scope: POST with a read-only key id", http("POST", API + "/reports", headers, body)[0], 403)

    new_private_key = Ed25519PrivateKey.generate()
    new_id = store.register_public_key("report-bot", new_private_key.public_key().public_bytes_raw(), ["reports:read"])
    get = lambda key, kid: http("GET", API + "/reports", sign(key, kid, "GET", "/reports"))[0]
    expect("rotation: the old key pair still works", get(private_key, key_id), 200)
    expect("rotation: the new key pair works too", get(new_private_key, new_id), 200)
    store.revoke(key_id)
    expect("old key pair, right after revoking it", get(private_key, key_id), 401)
    expect("new key pair", get(new_private_key, new_id), 200)


def form(url, fields, headers=None):
    status, body = http("POST", url, headers, urllib.parse.urlencode(fields).encode())
    return status, json.loads(body) if body else {}


def get_token(scope=None):
    fields = {"grant_type": "client_credentials", "client_id": "report-bot", "client_secret": "fake-secret-report-bot"}
    return form(ISSUER + "/protocol/openid-connect/token", fields | ({"scope": scope} if scope else {}))


def introspect(token):
    return form(ISSUER + "/protocol/openid-connect/token/introspect",
                {"token": token, "client_id": "report-api", "client_secret": "fake-secret-report-api"})[1].get("active")


def enable_client(enabled):
    _, admin = form(KEYCLOAK + "/realms/master/protocol/openid-connect/token",
                    {"grant_type": "password", "client_id": "admin-cli", "username": "admin", "password": "fake-admin-password"})
    headers = {"Authorization": "Bearer " + admin["access_token"], "Content-Type": "application/json"}
    clients = KEYCLOAK + "/admin/realms/zlab-demo/clients"
    client = json.loads(http("GET", clients + "?clientId=report-bot", headers)[1])[0]
    client["enabled"] = enabled
    status, _ = http("PUT", f"{clients}/{client['id']}", headers, json.dumps(client).encode())
    assert status == 204, status


def oauth():
    section("For comparison: OAuth 2.0 client credentials, checked locally as a JWT")
    status, answer = get_token()
    token, got_at = answer.get("access_token", ""), time.time()
    expect("get a token", status, 200)
    expect("a refresh token came with it", "refresh_token" in answer, False)
    expect("call with the token", with_bearer(token), 200)
    expect("wrong scope: POST with a read token", with_bearer(token, "POST", body=b"{}"), 403)
    expect("POST with a token that asked for reports:write", with_bearer(get_token("reports:write")[1]["access_token"], "POST", body=b"{}"), 200)
    enable_client(False)
    expect("client disabled: ask for a new token", get_token()[0], 401)
    expect("client disabled: the token issued before", with_bearer(token), 200)
    expect("client disabled: is it active, asking the provider", introspect(token), False)
    time.sleep(max(0, got_at + answer["expires_in"] + 1 - time.time()))
    expect(f"the same token after its {answer['expires_in']} seconds", with_bearer(token), 401)
    enable_client(True)
    with open(SAVED_TOKEN, "w") as file:
        json.dump(get_token()[1], file)


def provider_down():
    section("The identity provider is stopped")
    with open(SAVED_TOKEN) as file:
        token = json.load(file)["access_token"]
    expect("ask for a new token (0 = no answer)", get_token()[0], 0)
    expect("a token issued before, signing keys cached by the API", with_bearer(token), 200)
    _, key = store.issue_bearer("report-bot", ["reports:read"])
    expect("a bearer key from the API's own table", with_bearer(key), 200)


def hash_cost():
    section("Cost of one guess against a stolen table (this machine, one core)")
    secret = secrets.token_urlsafe(32).encode()
    started = time.perf_counter()
    for _ in range(200_000):
        hashlib.sha256(secret).digest()
    fast = (time.perf_counter() - started) / 200_000
    started = time.perf_counter()
    for _ in range(5):
        hashlib.scrypt(secret, salt=b"fake-salt-16byte", n=2**17, r=8, p=1, maxmem=2**28)
    slow = (time.perf_counter() - started) / 5
    print(f"  SHA-256 {fast * 1e6:.2f} microseconds, scrypt (N=2^17, r=8, p=1) {slow * 1e3:.0f} milliseconds")


if __name__ == "__main__":
    if sys.argv[1:] == ["provider-down"]:
        provider_down()
    else:
        way_1(), way_2(), oauth(), hash_cost()
