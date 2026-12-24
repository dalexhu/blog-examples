import java.util.*;
import java.util.concurrent.*;
import java.util.concurrent.atomic.*;
import java.util.function.*;

/** Strategy, State and Template Method: three kinds of branches. */
public class Branches {
    // ---- Strategy: the caller chooses
    enum Shipping {
        PICKUP(g -> 0), STANDARD(g -> 500 + g / 100 * 10), EXPRESS(g -> 1500 + g / 100 * 25);
        final IntUnaryOperator cents;
        Shipping(IntUnaryOperator cents) { this.cents = cents; }
    }

    // ---- State: what happened so far decides
    enum Status {
        NEW, PAID, SHIPPED, CANCELLED;
        static final Map<Status, Set<Status>> NEXT = Map.of(
                NEW, Set.of(PAID, CANCELLED),
                PAID, Set.of(SHIPPED, CANCELLED),
                SHIPPED, Set.of(),
                CANCELLED, Set.of());
        Status to(Status next) {
            if (!NEXT.get(this).contains(next)) throw new IllegalStateException(this + " -> " + next + " is not allowed");
            return next;
        }
    }

    /** Two requests ship the same order at the same moment. Returns how many parcels were sent. */
    static int shipTwice(boolean atomic) throws Exception {
        var status = new AtomicReference<>(Status.PAID);
        var parcels = new AtomicInteger();
        var bothChecked = new CyclicBarrier(2);
        Runnable ship = () -> {
            var seen = status.get();
            seen.to(Status.SHIPPED);                       // both see PAID, so both may go on
            try { bothChecked.await(); } catch (Exception e) { throw new IllegalStateException(e); }
            if (atomic) {                                  // UPDATE ... WHERE id = ? AND status = 'PAID'
                if (!status.compareAndSet(seen, Status.SHIPPED)) return;
            } else {                                       // UPDATE ... WHERE id = ?
                status.set(Status.SHIPPED);
            }
            parcels.incrementAndGet();
        };
        var a = new Thread(ship);
        var b = new Thread(ship);
        a.start(); b.start();
        a.join(); b.join();
        return parcels.get();
    }

    // ---- Template Method: fixed steps, some of them different
    static abstract class Import {
        Import() { prepare(); }                            // calls a method of a class that isn't built yet
        protected void prepare() {}
        protected void check(String row) { if (row.isBlank()) throw new IllegalArgumentException("empty row"); }
        protected abstract void save(String row);
        final void run(String row) { check(row); save(row); }
    }
    static class Orders extends Import {
        private final List<String> log = new ArrayList<>();
        @Override protected void prepare() { log.add("prepared"); }
        @Override protected void save(String row) {}
    }
    static class Customers extends Import {
        int saved;
        @Override protected void check(String row) {       // forgot super.check(row)
            if (row.length() > 20) throw new IllegalArgumentException("too long");
        }
        @Override protected void save(String row) { saved++; }
    }

    /** The same steps, with the parts that differ passed in. The common check can't be skipped. */
    static void importRow(String row, Consumer<String> extraCheck, Consumer<String> save) {
        if (row.isBlank()) throw new IllegalArgumentException("empty row");
        extraCheck.accept(row);
        save.accept(row);
    }

    static String outcome(Callable<?> c) {
        try { return String.valueOf(c.call()); }
        catch (Exception e) { return e.getClass().getSimpleName() + ": " + e.getMessage(); }
    }

    public static void main(String[] args) throws Exception {
        System.out.println("== strategy");
        Map<String, IntUnaryOperator> table = Map.of("express", Shipping.EXPRESS.cents);
        System.out.println("express, 2 kg:              " + Shipping.EXPRESS.cents.applyAsInt(2000));
        System.out.println("typo in a map:              " + outcome(() -> table.get("expres").applyAsInt(1)));
        System.out.println("typo with an enum:          " + outcome(() -> Shipping.valueOf("EXPRES")));

        System.out.println("== state");
        int allowed = 0;
        for (var s : Status.values()) allowed += Status.NEXT.get(s).size();
        System.out.println("moves possible / allowed:   " + 4 * 3 + " / " + allowed);
        System.out.println("ship a cancelled order:     " + outcome(() -> Status.CANCELLED.to(Status.SHIPPED)));
        System.out.println("two requests, plain set:    " + shipTwice(false) + " parcels");
        System.out.println("two requests, compare+set:  " + shipTwice(true) + " parcel");

        System.out.println("== template method");
        System.out.println("hook called by constructor: " + outcome(Orders::new));
        // The constructor of Import only calls an empty prepare() here, so this one can be built.
        var customers = new Customers();
        customers.run(" ");
        System.out.println("check() without super:      empty rows saved: " + customers.saved);
        System.out.println("steps passed as functions:  "
                + outcome(() -> { importRow(" ", r -> {}, r -> {}); return "saved"; }));
    }
}
