import java.util.*;
import java.util.concurrent.*;
import java.util.concurrent.atomic.*;

/** The same work on platform threads and on virtual threads. Runs on Java 21 and 25. */
public class Threads {
    interface Work { void run() throws Exception; }

    static long time(ExecutorService pool, int tasks, Work work) throws Exception {
        long start = System.nanoTime();
        try (pool) {
            var all = new ArrayList<Future<?>>();
            for (int i = 0; i < tasks; i++) all.add(pool.submit(() -> { work.run(); return null; }));
            for (var f : all) f.get();
        }
        return (System.nanoTime() - start) / 1_000_000;
    }

    static void line(String what, long ms) { System.out.printf("%-52s %6d ms%n", what, ms); }

    static void spin() {
        long x = 1;
        for (int i = 0; i < 150_000_000; i++) x = x * 31 + i;
        if (x == 42) System.out.println();
    }

    public static void main(String[] args) throws Exception {
        System.out.println("Java " + Runtime.version().feature() + ", " + Runtime.getRuntime().availableProcessors() + " processors");
        time(Executors.newVirtualThreadPerTaskExecutor(), 1000, () -> Thread.sleep(1)); // warm up

        line("wait: 2000 x 100 ms, pool of 200", time(Executors.newFixedThreadPool(200), 2000, () -> Thread.sleep(100)));
        line("wait: 2000 x 100 ms, virtual threads", time(Executors.newVirtualThreadPerTaskExecutor(), 2000, () -> Thread.sleep(100)));

        spin(); spin();
        line("compute: 16 tasks, pool of 2", time(Executors.newFixedThreadPool(2), 16, Threads::spin));
        line("compute: 16 tasks, virtual threads", time(Executors.newVirtualThreadPerTaskExecutor(), 16, Threads::spin));

        // Every task has its own lock, so nobody waits for anybody else's.
        line("wait inside synchronized: 100 x 100 ms", time(Executors.newVirtualThreadPerTaskExecutor(), 100, () -> {
            synchronized (new Object()) { Thread.sleep(100); }
        }));

        // A service that can take ten callers at once.
        for (boolean limited : new boolean[] {false, true}) {
            var inside = new AtomicInteger(); var refused = new AtomicInteger(); var gate = new Semaphore(10);
            Work call = () -> {
                try {
                    if (inside.incrementAndGet() > 10) { refused.incrementAndGet(); return; }
                    Thread.sleep(20);
                } finally { inside.decrementAndGet(); }
            };
            time(Executors.newVirtualThreadPerTaskExecutor(), 500, !limited ? call : () -> {
                gate.acquire();
                try { call.run(); } finally { gate.release(); }
            });
            System.out.printf("%-52s %6d refused%n", "500 calls, room for 10" + (limited ? ", with a semaphore" : ""), refused.get());
        }

        // A buffer kept in a ThreadLocal is reused by a pool, but made again for every virtual thread.
        for (boolean virtual : new boolean[] {false, true}) {
            var made = new AtomicInteger();
            var buffer = ThreadLocal.withInitial(() -> { made.incrementAndGet(); return new byte[1024]; });
            time(virtual ? Executors.newVirtualThreadPerTaskExecutor() : Executors.newFixedThreadPool(20), 2000, () -> { buffer.get(); Thread.sleep(1); });
            System.out.printf("%-52s %6d buffers%n", "2000 tasks with a ThreadLocal, " + (virtual ? "virtual threads" : "pool of 20"), made.get());
        }
    }
}
