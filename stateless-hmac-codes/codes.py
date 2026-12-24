"""Verification codes that are computed from a key instead of being stored."""
import hashlib, hmac, secrets, time

KEY = secrets.token_bytes(32)
STEP, VALID = 30, 15 * 60


def short_code(who, step):
    """Six digits from who and the 30-second step, as in RFC 4226."""
    d = hmac.new(KEY, f"{who}|{step}".encode(), hashlib.sha256).digest()
    i = d[-1] & 15
    return f"{(int.from_bytes(d[i:i + 4], 'big') & 0x7FFFFFFF) % 10**6:06d}"


def accepted(who, now):
    return {short_code(who, now // STEP - i) for i in range(VALID // STEP + 1)}


def token(user, state, expires):
    sig = hmac.new(KEY, f"{user}|{expires}|{state}".encode(), hashlib.sha256).hexdigest()
    return f"{user}|{expires}|{sig}"


def check(tok, state_of, now):
    user, expires, _ = tok.split("|")
    return hmac.compare_digest(tok, token(user, state_of(user), int(expires))) and now < int(expires)


now = int(time.time())
print("== a six-digit code, valid for 15 minutes, nothing stored")
code = short_code("ann", now // STEP)
print(f"   first use accepted: {code in accepted('ann', now)}, second use: {code in accepted('ann', now)}, "
      f"10 minutes later: {code in accepted('ann', now + 600)}, 16 minutes later: {code in accepted('ann', now + 960)}")
new = short_code("ann", (now + 60) // STEP)
print(f"   after asking for a new code, the old one still works: {code in accepted('ann', now + 60) and new != code}")

print("== guessing, without a limit on attempts")
n = VALID // STEP + 1
print(f"   codes accepted at the same moment: {n} of 1,000,000")
for tries in (5, 1000, 22000, 90000):
    print(f"   {tries:>6} attempts: {100 * (1 - (1 - n / 10**6) ** tries):.2f}% chance of a hit")
hits = 0
for r in range(200):
    ok = accepted(f"user{r}", now)
    hits += any(f"{secrets.randbelow(10**6):06d}" in ok for _ in range(22000))
print(f"   simulated, 200 accounts with 22000 guesses each: {hits / 2:.0f}% broken into")

print("== a password reset link signed together with the current password hash")
users = {"ann": "hash-of-old-password"}
link = token("ann", users["ann"], now + 3600)
print(f"   before the reset: {check(link, users.get, now)}")
users["ann"] = "hash-of-new-password"
print(f"   same link after the reset: {check(link, users.get, now)}")
forged = link.replace("ann", "bob")
users["bob"] = "x"
print(f"   link changed to another user: {check(forged, users.get, now)}")
