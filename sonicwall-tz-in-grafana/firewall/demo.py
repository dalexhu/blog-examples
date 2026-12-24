"""Send made-up firewall log lines, then check what the exporter and Loki make of them."""
import json, re, socket, sys, time, urllib.error, urllib.parse, urllib.request

HEAD = '<134>  id=firewall sn=000000000000 time="2030-01-01 12:00:00 UTC" fw=203.0.113.1 '
LINES = [
    # kept: a connection from the internet
    'pri=6 c=1024 gcat=6 m=537 msg="Connection Closed" src=203.0.113.50:40001:X1 dst=192.0.2.10:443:X0 proto=tcp/https sent=1200 rcvd=5400 cdur=900 n=1 fw_action="NA"',
    # dropped: the same from inside, and the matching "opened" record
    'pri=6 c=1024 gcat=6 m=537 msg="Connection Closed" src=192.0.2.21:50001:X0 dst=203.0.113.80:443:X1 proto=tcp/https sent=900 rcvd=7000 cdur=700 n=2 fw_action="NA"',
    'pri=6 c=262144 gcat=6 m=98 msg="Connection Opened" src=192.0.2.21:50002:X0 dst=203.0.113.80:443:X1 proto=tcp/https sent=52 n=3 fw_action="NA"',
    # dropped: somebody's browsing
    'pri=6 c=1024 gcat=2 m=97 msg="Web site hit" src=192.0.2.21:50003:X0 dst=203.0.113.80:443:X1 proto=tcp/https dstname=www.example.com arg=/ n=4',
    # kept: intrusion prevention between two internal networks
    'pri=1 c=32 gcat=3 m=609 msg="IPS Prevention Alert: EXAMPLE Made-up Signature" sid=99999 ipscat=EXAMPLE ipspri=2 src=192.0.2.10:51000:X0 dst=198.51.100.20:9000:X2 proto=tcp/9000 n=5 fw_action="drop"',
    # kept: no port in the address, and a value in single quotes
    'pri=4 c=32 gcat=5 m=1388 msg="IPSec VPN Decryption Failed" src=203.0.113.9 dst=203.0.113.1 appName=\'Example App\' note="Replay check failure." n=6',
]

def get(url):
    try:
        with urllib.request.urlopen(url, timeout=20) as r:
            return r.read().decode()
    except urllib.error.HTTPError as e:
        return e.read().decode()

def wait(url, text=""):
    for _ in range(60):
        try:
            if text in get(url): return
        except OSError: pass
        time.sleep(1)
    sys.exit(f"not ready: {url}")

def query(q):
    u = "http://loki:3100/loki/api/v1/query_range?" + urllib.parse.urlencode({"query": q, "since": "1h", "limit": 5000})
    return json.loads(get(u))["data"]["result"]

failed = False
def check(what, ok, detail=""):
    global failed; failed |= not ok
    print("ok  " if ok else "FAIL", what, detail)

wait("http://loki:3100/ready", "ready"); wait("http://alloy:12345/-/ready"); wait("http://snmp-exporter:9116/-/healthy")

# --- SNMP
snmp = lambda auth: get(f"http://snmp-exporter:9116/snmp?target=firewall&module=sonicwall&auth={auth}")
m = snmp("firewall_v3")
for line in m.splitlines():
    if re.match(r"sonic", line): print("    " + line)
check("SNMPv3: CPU, connections and the tunnel", "sonicCurrentCPUUtil 17" in m and 'dst="198.51.100.0"' in m)
check("SNMPv3: 64-bit interface counters", 'ifHCInOctets{ifIndex=' in m)
for auth in ("wrong_user", "wrong_auth", "wrong_priv"):
    r = snmp(auth)
    print(f"    {auth}: " + r.strip().splitlines()[-1].split("}: ")[-1])
    check(f"{auth} gives no metrics", "sonicCurrentCPUUtil 17" not in r)

# --- syslog
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
send = lambda t: s.sendto(t.encode(), ("alloy", 1514))
for l in LINES: send(HEAD + l)
for i in range(1, 201):   # 200 visitors, 200 addresses
    send(HEAD + f'pri=6 c=1024 gcat=6 m=537 msg="Connection Closed" src=203.0.113.{i}:41000:X1 dst=192.0.2.11:443:X0 proto=tcp/https sent=100 rcvd=200 n={i}'); time.sleep(.005)
time.sleep(5)

r = query('{job="firewall"} != "192.0.2.11"')
lines = [v[1] for x in r for v in x["values"]]
for l in lines: print("    " + l[:150])
check("3 of the 6 sample lines are kept", len(lines) == 3)
check("levels are labels", {x["stream"].get("level") for x in r} >= {"info", "alert", "warning"})
q = '''sum by (src, dst, sid) (count_over_time({job="firewall"} |= "IPS Prevention Alert"
  | regexp ` src=(?P<src>[0-9.]+)` | regexp ` dst=(?P<dst>[0-9.]+)` | regexp ` sid=(?P<sid>[0-9]+)`
  | src=ip("192.0.2.0/24") or src=ip("198.51.100.0/24") | dst=ip("192.0.2.0/24") or dst=ip("198.51.100.0/24") [1h]))'''
r = query(q)
check("IPS between internal networks", len(r) == 1, str(r[0]["metric"]) if r else "")
r = query('{job="firewall"} |= " m=1388 " | logfmt | line_format "{{.msg}} | {{.src}} | {{.note}} | {{.appName}} | {{.__error__}}"')
print("    logfmt:", r[0]["values"][0][1] if r else None)
u = "http://loki:3100/loki/api/v1/series?" + urllib.parse.urlencode({"match[]": '{job="firewall"}'})
n = len(json.loads(get(u))["data"])
got = len({v[1] for x in query('{job="firewall"} |= "192.0.2.11"') for v in x["values"]})
check("200 addresses, still a handful of streams", got == 200 and n <= 4, f"lines={got} streams={n}")
for l in get("http://alloy:12345/metrics").splitlines():
    if l.startswith("loki_process_dropped_lines_total"): print("    " + l)
sys.exit(failed)
