"""Sends an order ten times a second until /tmp/stop exists, then prints what happened to them."""
import os, threading, time, urllib.request

results = []


def order():
    start = time.time()
    try:
        ok = urllib.request.urlopen('http://lb/', data=b'order', timeout=20).status == 200
    except Exception:
        ok = False
    results.append((ok, time.time() - start))


threads = []
while not os.path.exists('/tmp/stop'):
    threads.append(threading.Thread(target=order))
    threads[-1].start()
    time.sleep(0.1)
for t in threads:
    t.join()
os.remove('/tmp/stop')
print(f'{len(results)} orders, {sum(not ok for ok, _ in results)} failed, '
      f'{sum(ok and s > 1 for ok, s in results)} took over 1 s, slowest {max(s for _, s in results):.1f} s')
