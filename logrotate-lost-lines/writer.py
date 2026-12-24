"""Writes numbered lines as fast as it can for some seconds. SIGHUP makes it open the file again."""
import signal, sys, time

path, mode, seconds = sys.argv[1], sys.argv[2], float(sys.argv[3])
out = open(path, mode, buffering=1)
again = False


def hup(*_):
    global again
    again = True


signal.signal(signal.SIGHUP, hup)
end, n = time.time() + seconds, 0
while time.time() < end:
    if again:
        out.close()
        out, again = open(path, mode, buffering=1), False
    n += 1
    out.write(f"line {n}\n")
print(n)
