"""What both sides must agree on: the exact text that is signed."""
import hashlib

AUDIENCE = "report-api"      # keeps a signature for one service from being used on another
MAX_CLOCK_DIFFERENCE = 60    # seconds


def message(key_id, method, target, body, timestamp, nonce):
    return "\n".join(["demo-request-v1", AUDIENCE, key_id, method, target,
                      hashlib.sha256(body).hexdigest(), str(timestamp), nonce]).encode()
