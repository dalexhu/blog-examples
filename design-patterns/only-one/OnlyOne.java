import java.net.*;
import java.time.*;
import java.util.*;
import java.util.concurrent.*;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.function.Supplier;

/** Singleton: how "only one" turns into two, and why it makes tests fail. */
public class OnlyOne {
    // ---- Created on first use, without a lock
    static class Lazy {
        static final AtomicInteger made = new AtomicInteger();
        static final CyclicBarrier bothInside = new CyclicBarrier(2);
        static Lazy instance;
        Lazy() { made.incrementAndGet(); }
        static Lazy get() throws Exception {
            if (instance == null) {
                bothInside.await();                                // both threads got this far
                instance = new Lazy();
            }
            return instance;
        }
    }
    // ---- The holder: the JVM takes care of the lock
    static class Holder {
        private static class In { static final Holder INSTANCE = new Holder(); }
        static Holder get() { return In.INSTANCE; }
    }
    // ---- A singleton whose first start fails
    static class Config {
        static boolean databaseUp = false;
        private static class In { static final Config INSTANCE = new Config(); }
        Config() { if (!databaseUp) throw new IllegalStateException("database is down"); }
        static Config get() { return In.INSTANCE; }
    }
    // ---- One object, two users
    static class Service {
        private String user;                                       // belongs to a request, but lives in the singleton
        final CyclicBarrier step = new CyclicBarrier(2);
        String greet(String name) throws Exception { user = name; step.await(); return name + " sees the page of " + user; }
    }
    // ---- Global state and tests
    static class Settings { static final Settings INSTANCE = new Settings(); String currency = "CAD"; }
    static String price() { return "10 " + Settings.INSTANCE.currency; }

    static boolean isWeekend(Clock clock) {
        var day = LocalDate.now(clock).getDayOfWeek();
        return day == DayOfWeek.SATURDAY || day == DayOfWeek.SUNDAY;
    }

    static <T> List<T> twoThreads(Callable<T> a, Callable<T> b) throws Exception {
        try (var pool = Executors.newFixedThreadPool(2)) {
            var x = pool.submit(a); var y = pool.submit(b);
            return List.of(x.get(), y.get());
        }
    }
    static String outcome(Supplier<?> s) {
        try { s.get(); return "works"; } catch (Throwable t) { return t.getClass().getSimpleName(); }
    }

    public static void main(String[] args) throws Exception {
        System.out.println("== how many are there?");
        twoThreads(Lazy::get, Lazy::get);
        System.out.println("first use by two threads, no lock: " + Lazy.made.get());
        System.out.println("holder class, two threads:         " + (twoThreads(Holder::get, Holder::get).stream().distinct().count()));
        URL[] here = {OnlyOne.class.getProtectionDomain().getCodeSource().getLocation()};
        var enums = new HashSet<Object>();
        for (int i = 0; i < 2; i++) enums.add(new URLClassLoader(here, null).loadClass("OnlyOne$Single").getEnumConstants()[0]);
        System.out.println("enum, loaded by two applications:  " + enums.size());

        System.out.println("== the first start fails");
        System.out.println("database down:     " + outcome(Config::get));
        Config.databaseUp = true;
        System.out.println("database up again: " + outcome(Config::get));

        System.out.println("== a field in a shared object");
        var service = new Service();
        twoThreads(() -> service.greet("ann"), () -> service.greet("bob")).stream().filter(s -> !s.matches("(\\w+) .* \\1"))
                .map(s -> s.replaceAll("ann|bob", "X").replaceFirst("X(.*)X", "one user$1another user")).forEach(System.out::println);

        System.out.println("== tests that depend on their order");
        Supplier<String> testPrice = () -> price().equals("10 CAD") ? "pass" : "FAIL, got " + price();
        Runnable testEuro = () -> Settings.INSTANCE.currency = "EUR";
        System.out.println("price test first:  " + testPrice.get());
        testEuro.run();
        System.out.println("price test second: " + testPrice.get());

        System.out.println("== pass it in instead");
        var saturday = Clock.fixed(Instant.parse("2026-03-07T12:00:00Z"), ZoneOffset.UTC);
        System.out.println("weekend on a fixed Saturday: " + isWeekend(saturday));
    }

    enum Single { INSTANCE }
}
