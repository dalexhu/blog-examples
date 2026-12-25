import java.util.concurrent.*;
import java.util.concurrent.StructuredTaskScope.*;

/** Structured concurrency (preview) and scoped values (final) on Java 25. */
public class Scope {
    static final ScopedValue<String> USER = ScopedValue.newInstance();

    static String slow(String name, long ms) throws InterruptedException {
        try { Thread.sleep(ms); System.out.println("  " + name + " finished for " + USER.get()); return name; }
        catch (InterruptedException e) { System.out.println("  " + name + " was cancelled"); throw e; }
    }
    static String broken() throws Exception { Thread.sleep(100); throw new IllegalStateException("no stock"); }

    static void show(String title, Callable<String> body) throws Exception {
        System.out.println(title);
        long start = System.nanoTime();
        String result;
        try { result = body.call(); } catch (Exception e) { result = e.getClass().getSimpleName() + ": " + e.getCause(); }
        System.out.printf("  -> %s, after about %.1f s%n", result, (System.nanoTime() - start) / 1e9);
    }

    public static void main(String[] args) throws Exception {
        ScopedValue.where(USER, "Ann").run(() -> { try { all(); } catch (Exception e) { throw new RuntimeException(e); } });
        System.out.println("outside the scope, is USER set? " + USER.isBound());
    }

    static void all() throws Exception {
        show("both succeed", () -> {
            try (var scope = StructuredTaskScope.open()) {
                var price = scope.fork(() -> slow("price", 200));
                var stock = scope.fork(() -> slow("stock", 300));
                scope.join();
                return price.get() + " + " + stock.get();
            }
        });
        show("one fails: executor and Future", () -> {
            try (var pool = Executors.newVirtualThreadPerTaskExecutor()) {
                var user = USER.get(); // an executor does not pass the value on
                var price = pool.submit(() -> ScopedValue.where(USER, user).call(() -> slow("price", 1000)));
                var stock = pool.submit(Scope::broken);
                return stock.get() + price.get();
            }
        });
        show("one fails: structured", () -> {
            try (var scope = StructuredTaskScope.open()) {
                var price = scope.fork(() -> slow("price", 1000));
                var stock = scope.fork(Scope::broken);
                scope.join();
                return price.get() + stock.get();
            }
        });
        show("first answer wins", () -> {
            try (var scope = StructuredTaskScope.open(Joiner.<String>anySuccessfulResultOrThrow())) {
                scope.fork(() -> slow("mirror 1", 1000));
                scope.fork(() -> slow("mirror 2", 200));
                return scope.join();
            }
        });
    }
}
