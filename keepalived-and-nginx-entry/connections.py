"""What happens to connections that are already open when the address moves?"""
import http.client, threading, time

idle = http.client.HTTPConnection("192.0.2.100", timeout=5)
idle.request("GET", "/")
print("open connection: first answer from", idle.getresponse().read().decode().strip(), flush=True)


def download():
    c = http.client.HTTPConnection("192.0.2.100", timeout=6)
    c.request("GET", "/big.bin")
    r, got, last = c.getresponse(), 0, time.time()
    try:
        while chunk := r.read(20000):
            got, last = got + len(chunk), time.time()
        print("download: finished")
    except OSError as e:
        print(f"download: {type(e).__name__} after {time.time() - last:.0f} s of silence, {got // 1000} KB of 20971 KB")


t = threading.Thread(target=download)
t.start()
time.sleep(5)                       # the address moves during this pause
try:
    idle.request("GET", "/")
    print("open connection: second answer from", idle.getresponse().read().decode().strip())
except (OSError, http.client.HTTPException) as e:
    print("open connection: second request fails with", type(e).__name__)
t.join()
