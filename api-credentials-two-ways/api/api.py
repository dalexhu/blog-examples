"""A tiny API that accepts three kinds of credential and turns each into (caller, scopes)."""
import base64
import json
import os
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import jwt
from cryptography.exceptions import InvalidSignature
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PublicKey

import signing
import store

ISSUER = os.environ["ISSUER"]
JWKS = jwt.PyJWKClient(ISSUER + "/protocol/openid-connect/certs", cache_jwk_set=True, lifespan=300)
NEEDED = {"GET": "reports:read", "POST": "reports:write"}


def by_bearer_key(key):
    row = store.check_bearer(key)
    if row:
        store.touch(row["id"])
        return row["owner"], row["scopes"].split()
    return None


def by_signature(headers, method, target, body):
    key_id, nonce = headers.get("X-Key-Id", ""), headers.get("X-Nonce", "")
    try:
        timestamp = int(headers.get("X-Timestamp", ""))
        signature = base64.b64decode(headers.get("X-Signature", ""), validate=True)
    except ValueError:
        return None
    if abs(time.time() - timestamp) > signing.MAX_CLOCK_DIFFERENCE or not 16 <= len(nonce) <= 64:
        return None
    row = store.find_live(key_id, "SIGNED")
    if row is None:
        return None
    public_key = Ed25519PublicKey.from_public_bytes(base64.b64decode(row["public_key"]))
    try:
        public_key.verify(signature, signing.message(key_id, method, target, body, timestamp, nonce))
    except InvalidSignature:
        return None
    # Only after the signature: strangers must not be able to fill the nonce table.
    if not store.first_use(key_id, nonce, 2 * signing.MAX_CLOCK_DIFFERENCE + 5):
        return None
    store.touch(key_id)
    return row["owner"], row["scopes"].split()


def by_token(token):
    try:
        claims = jwt.decode(token, JWKS.get_signing_key_from_jwt(token).key, algorithms=["RS256"],
                            issuer=ISSUER, audience=signing.AUDIENCE,
                            options={"require": ["exp", "iss", "aud"]})
    except jwt.PyJWTError:
        return None
    return claims.get("azp", "?"), claims.get("scope", "").split()


class Handler(BaseHTTPRequestHandler):
    def authenticate(self, body):
        authorization = self.headers.get("Authorization", "")
        if self.headers.get("X-Key-Id"):
            return None if authorization else by_signature(self.headers, self.command, self.path, body)
        if not authorization.startswith("Bearer "):
            return None
        value = authorization[len("Bearer "):]
        return by_bearer_key(value) if value.startswith("demo.") else by_token(value)

    def handle_request(self):
        if self.path == "/health":
            return self.answer(200, {"status": "up"})
        length = int(self.headers.get("Content-Length") or 0)
        if length > 65536:
            self.close_connection = True
            return self.answer(413, {"error": "too_large"})
        caller = self.authenticate(self.rfile.read(length))
        if caller is None:   # one answer for unknown, wrong, expired and revoked
            return self.answer(401, {"error": "invalid_token"}, 'Bearer error="invalid_token"')
        name, scopes = caller
        if NEEDED[self.command] not in scopes:
            return self.answer(403, {"error": "insufficient_scope"}, 'Bearer error="insufficient_scope"')
        self.answer(200, {"caller": name})

    do_GET = do_POST = handle_request

    def answer(self, status, body, challenge=None):
        data = json.dumps(body).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        if challenge:
            self.send_header("WWW-Authenticate", challenge)
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, *args):
        pass   # never log headers; a real service logs credential id, route and status


if __name__ == "__main__":
    store.connect()
    ThreadingHTTPServer(("0.0.0.0", 8000), Handler).serve_forever()
