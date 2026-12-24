"""The credential table: issue, look up, revoke. No plaintext secret is ever stored."""
import base64
import hashlib
import hmac
import os
import secrets
import sqlite3
import time

DB = os.environ.get("DB", "/tmp/credentials.db")

SCHEMA = """
CREATE TABLE IF NOT EXISTS credential (
    id           TEXT PRIMARY KEY,   -- public, safe to log
    owner        TEXT NOT NULL,      -- which caller this belongs to
    mode         TEXT NOT NULL,      -- BEARER or SIGNED
    secret_hash  TEXT,               -- BEARER only: SHA-256 of the secret part
    public_key   TEXT,               -- SIGNED only: Ed25519 public key, base64
    scopes       TEXT NOT NULL,
    expires_at   REAL NOT NULL,
    revoked_at   REAL,
    last_used_at REAL
);
CREATE TABLE IF NOT EXISTS used_nonce (
    credential_id TEXT, nonce TEXT, seen_at REAL, PRIMARY KEY (credential_id, nonce)
);
"""


def connect():
    db = sqlite3.connect(DB, timeout=5, isolation_level=None)
    db.row_factory = sqlite3.Row
    db.executescript(SCHEMA)
    return db


def sha256(text):
    return hashlib.sha256(text.encode()).hexdigest()


def issue_bearer(owner, scopes, days=90):
    """Returns the full key. This is the only moment it exists on our side."""
    key_id, secret = secrets.token_hex(8), secrets.token_urlsafe(32)
    _insert(key_id, owner, "BEARER", sha256(secret), None, scopes, days)
    return key_id, f"demo.{key_id}.{secret}"


def register_public_key(owner, public_key_bytes, scopes, days=90):
    """The caller keeps the private key; we only ever see the public half."""
    key_id = secrets.token_hex(8)
    _insert(key_id, owner, "SIGNED", None, base64.b64encode(public_key_bytes).decode(), scopes, days)
    return key_id


def _insert(key_id, owner, mode, secret_hash, public_key, scopes, days):
    with connect() as db:
        db.execute("INSERT INTO credential VALUES (?,?,?,?,?,?,?,NULL,NULL)",
                   (key_id, owner, mode, secret_hash, public_key, " ".join(scopes), time.time() + days * 86400))


def revoke(key_id):
    with connect() as db:
        db.execute("UPDATE credential SET revoked_at = ? WHERE id = ? AND revoked_at IS NULL", (time.time(), key_id))


def find_live(key_id, mode):
    with connect() as db:
        return db.execute(
            "SELECT * FROM credential WHERE id = ? AND mode = ? AND revoked_at IS NULL AND expires_at > ?",
            (key_id, mode, time.time())).fetchone()


def check_bearer(key):
    try:
        _, key_id, secret = key.split(".")
    except ValueError:
        return None
    row = find_live(key_id, "BEARER")
    if row is None or not hmac.compare_digest(row["secret_hash"], sha256(secret)):
        return None
    return row


def first_use(key_id, nonce, keep_seconds):
    """True once per nonce. The primary key decides, so two parallel requests cannot both win."""
    with connect() as db:
        db.execute("DELETE FROM used_nonce WHERE seen_at < ?", (time.time() - keep_seconds,))
        return db.execute("INSERT OR IGNORE INTO used_nonce VALUES (?,?,?)",
                          (key_id, nonce, time.time())).rowcount == 1


def touch(key_id):
    """At most one write a minute, so that reads do not all become writes."""
    now = time.time()
    with connect() as db:
        db.execute("UPDATE credential SET last_used_at = ? WHERE id = ? AND (last_used_at IS NULL OR last_used_at < ?)",
                   (now, key_id, now - 60))
