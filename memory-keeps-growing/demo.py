"""Do the same work three times and look at the memory after each round."""
import ctypes, os, sys

libc = ctypes.CDLL('libc.so.6')
libc.malloc.restype = ctypes.c_void_p
libc.free.argtypes = [ctypes.c_void_p]
libc.memset.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_size_t]
MB = 1024 * 1024

def show(label):
    stat = dict(l.split() for l in open('/sys/fs/cgroup/memory.stat'))
    current = int(open('/sys/fs/cgroup/memory.current').read())
    about = lambda n: round(int(n) / MB / 50) * 50  # to the nearest 50 MB
    print(f"{label:34}{about(current):10}{about(stat['anon']):10}{about(stat['file']):10}{about(stat['shmem']):10}", flush=True)

def cache(n):
    """Writes a file on disk and reads it. The kernel keeps a copy in memory."""
    with open(f'/tmp/file{n}', 'wb') as f:
        for _ in range(100): f.write(os.urandom(MB))
        f.flush(); os.fsync(f.fileno())

def shm(n):
    """The same, but the directory is a tmpfs: the file IS memory."""
    with open(f'/dev/shm/file{n}', 'wb') as f:
        for _ in range(100): f.write(b'x' * MB)

pins = []
def allocate(count, size):
    blocks = [libc.malloc(size) for _ in range(count)]
    for b in blocks: libc.memset(b, 1, size)
    return blocks

def kept(n):
    """Frees everything except one block at the end, so the allocator keeps the space for next time."""
    blocks = allocate(1000, 100 * 1024)
    pins.extend(allocate(1, 100 * 1024))
    for b in blocks: libc.free(b)

lost = []
def leak(n):
    """Forgets to free."""
    lost.append(allocate(1000, 100 * 1024))

names = {'cache': 'reads files', 'shm': 'writes files to /dev/shm', 'kept': 'frees its memory', 'leak': 'forgets to free'}
what = sys.argv[1]
for n in (1, 2, 3):
    globals()[what](n)
    show(f'{names[what]}, round {n}')
if what == 'kept':
    libc.malloc_trim(0)
    show('  after malloc_trim')
