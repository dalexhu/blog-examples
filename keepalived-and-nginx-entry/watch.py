"""The client. Asks the virtual IP for a page every 100 ms, on a new connection each time.

watch.py                 run (also serves the small backend on port 9000)
watch.py report <since>  summarise the requests since a point in time
"""
import http.server, json, os, sys, threading, time, urllib.request

LOG = "/tmp/requests.log"
EVERY = 0.1


def ask():
    began = time.time()
    try:
        with urllib.request.urlopen("http://192.0.2.100/", timeout=0.5) as r:
            who = r.read().decode().strip()
    except OSError:
        who = None
    with open(LOG, "a") as f:
        f.write(json.dumps([began, time.time(), who]) + "\n")


class Backend(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        self.send_response(503 if os.path.exists("/tmp/backend-down") else 200)
        self.end_headers()

    def log_message(self, *args):
        pass


def report(since):
    rows = [json.loads(line) for line in open(LOG)]
    rows = [r for r in rows if r[0] >= since]
    failed = sum(1 for r in rows if r[2] is None)
    answers = sorted((r[1], r[2]) for r in rows if r[2])     # by the time the answer arrived
    times = [since] + [t for t, _ in answers] + [max(r[1] for r in rows)]
    gap = max(later - earlier for earlier, later in zip(times, times[1:]))
    owners = []
    for _, who in answers:
        if not owners or owners[-1] != who:
            owners.append(who)
    still = "" if times[-1] - times[-2] < 1 else "  STILL DOWN"
    print(f"answered by {' -> '.join(owners) or 'nobody'}; failed {failed} of {len(rows)}; "
          f"longest silence {gap:.1f} s{still}")


if len(sys.argv) > 2:
    report(float(sys.argv[2]))
else:
    server = http.server.ThreadingHTTPServer(("", 9000), Backend)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    while True:
        threading.Thread(target=ask, daemon=True).start()
        time.sleep(EVERY)
