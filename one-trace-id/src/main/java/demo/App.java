package demo;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.*;
import java.io.IOException;
import java.util.*;
import java.util.concurrent.*;
import java.util.function.Consumer;
import java.util.stream.IntStream;
import org.slf4j.*;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.http.ResponseEntity;
import org.springframework.stereotype.Component;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.filter.OncePerRequestFilter;

@SpringBootApplication
public class App {
    static final Logger log = LoggerFactory.getLogger(App.class);

    public static void main(String[] args) { SpringApplication.run(App.class, args); }

    /** Takes the id from nginx or makes a new one, for the log lines, the answer and the user. */
    @Component
    static class TraceFilter extends OncePerRequestFilter {
        @Override
        protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response, FilterChain chain) throws ServletException, IOException {
            String id = request.getHeader("X-Request-Id");
            if (id == null || !id.matches("[A-Za-z0-9._-]{8,64}")) id = newId();
            MDC.put("traceId", id);
            response.setHeader("X-Trace-Id", id);
            try { chain.doFilter(request, response); } finally { MDC.clear(); }
        }
    }
    static String newId() { return UUID.randomUUID().toString().replace("-", ""); }

    /** Runs the task with the id of the thread that hands it over, and then restores what was there. */
    static Runnable carry(Runnable task) {
        Map<String, String> captured = MDC.getCopyOfContextMap();
        return () -> {
            Map<String, String> before = MDC.getCopyOfContextMap();
            set(captured);
            try { task.run(); } finally { set(before); }
        };
    }
    static Runnable carryAndClear(Runnable task) {
        Map<String, String> captured = MDC.getCopyOfContextMap();
        return () -> { set(captured); try { task.run(); } finally { MDC.clear(); } };
    }
    static void set(Map<String, String> context) { if (context == null) MDC.clear(); else MDC.setContextMap(context); }

    @RestController
    static class Api {
        @GetMapping("/ready") String ready() { return "ok"; }

        @GetMapping("/orders/{id}")
        ResponseEntity<Map<String, String>> order(@PathVariable int id) {
            log.info("loading order {}", id);
            CompletableFuture.runAsync(carry(() -> log.info("asking the stock service"))).join();
            log.error("order {} could not be loaded", id);
            return ResponseEntity.status(500).body(new TreeMap<>(Map.of("message", "Something went wrong", "traceId", MDC.get("traceId"))));
        }

        @GetMapping(value = "/tests", produces = "text/plain")
        String tests() throws Exception {
            String mine = MDC.get("traceId");
            List<String> out = new ArrayList<>();
            ExecutorService pool = Executors.newFixedThreadPool(1);
            pool.submit(() -> {}).get(); // the thread exists before the request needs it
            out.add("-- which id does the other thread have?");
            row(out, "thread pool", mine, done -> pool.execute(() -> done.accept(MDC.get("traceId"))));
            row(out, "thread pool, id carried over", mine, done -> pool.execute(carry(() -> done.accept(MDC.get("traceId")))));
            row(out, "CompletableFuture.supplyAsync", mine, done -> CompletableFuture.runAsync(() -> done.accept(MDC.get("traceId"))));
            row(out, "a new virtual thread", mine, done -> Thread.startVirtualThread(() -> done.accept(MDC.get("traceId"))));

            Set<String> seen = ConcurrentHashMap.newKeySet();
            CountDownLatch together = new CountDownLatch(2);
            IntStream.range(0, 200).parallel().forEach(i -> { together.countDown(); try { together.await(1, TimeUnit.SECONDS); } catch (InterruptedException e) { } seen.add(String.valueOf(MDC.get("traceId"))); });
            out.add(line("parallel stream", seen.size() == 1 ? "all have it" : "some of the work has it, some doesn't"));

            out.add("-- somebody sets the id in a pool and doesn't remove it");
            pool.submit(() -> MDC.put("traceId", "of-another-request")).get();
            row(out, "the next task", mine, done -> pool.execute(() -> done.accept(MDC.get("traceId"))));

            out.add("-- the pool is full, so the task runs on the thread that handed it over");
            for (boolean restore : new boolean[] {false, true}) {
                ThreadPoolExecutor full = new ThreadPoolExecutor(1, 1, 0, TimeUnit.SECONDS, new SynchronousQueue<>(), new ThreadPoolExecutor.CallerRunsPolicy());
                CountDownLatch busy = new CountDownLatch(1);
                full.execute(() -> { try { busy.await(); } catch (InterruptedException e) { } });
                full.execute(restore ? carry(() -> {}) : carryAndClear(() -> {}));
                out.add(line(restore ? "afterwards, previous values restored" : "afterwards, MDC.clear()", describe(MDC.get("traceId"), mine)));
                MDC.put("traceId", mine);
                busy.countDown(); full.shutdown();
            }
            out.add("-- a saved event is retried later, by a scheduled job");
            record Event(String text, String traceId) {}
            Event saved = new Event("send the mail", mine);
            ExecutorService job = Executors.newSingleThreadExecutor();
            String without = job.submit(() -> { MDC.put("traceId", newId()); try { return MDC.get("traceId"); } finally { MDC.clear(); } }).get();
            String with = job.submit(() -> { MDC.put("traceId", saved.traceId()); try { return MDC.get("traceId"); } finally { MDC.clear(); } }).get();
            out.add(line("id of the job", describe(without, mine)));
            out.add(line("id stored with the event", describe(with, mine)));
            pool.shutdown(); job.shutdown();
            return String.join("\n", out) + "\n";
        }
        private static void row(List<String> out, String label, String mine, Consumer<Consumer<String>> work) throws Exception {
            CompletableFuture<String> seen = new CompletableFuture<>();
            work.accept(seen::complete);
            out.add(line(label, describe(seen.get(5, TimeUnit.SECONDS), mine)));
        }
        private static String line(String label, String value) { return String.format("%-42s%s", label, value); }
        private static String describe(String id, String mine) { return id == null ? "none" : id.equals(mine) ? "the id of the request" : id.contains("another") ? "the id of ANOTHER request" : "a different id"; }
    }
}
