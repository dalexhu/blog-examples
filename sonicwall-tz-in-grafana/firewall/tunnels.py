"""snmpd "pass" script: one VPN tunnel (a phase 2 SA) with index 7. Called with -g OID (get) or -n OID (get next)."""
import sys

BASE = (1, 3, 6, 1, 4, 1, 8741, 1, 3, 2, 1, 1, 1)
ROWS = {
    BASE + (3, 7): ("ipaddress", "192.0.2.0"),        # source network
    BASE + (5, 7): ("ipaddress", "198.51.100.0"),     # destination network
    BASE + (9, 7): ("counter", "5000000"),            # bytes encrypted
    BASE + (11, 7): ("counter", "7000000"),           # bytes decrypted
    BASE + (14, 7): ("string", "example-tunnel"),     # policy name
}

mode, oid = sys.argv[1], tuple(int(n) for n in sys.argv[2].strip(".").split("."))
hit = oid if mode == "-g" and oid in ROWS else None
if mode == "-n":
    hit = min((k for k in ROWS if k > oid), default=None)
if hit:
    print("." + ".".join(map(str, hit)), *ROWS[hit], sep="\n")
