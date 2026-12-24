import java.io.*;
import java.util.*;
import java.util.function.*;

/** What is left of some classic patterns in Java 21. */
public class Today {
    // Strategy: one method, so a lambda is enough. Map keeps the choice in one place.
    static final Map<String, IntUnaryOperator> SHIPPING = Map.of(
            "pickup", grams -> 0,
            "standard", grams -> 500 + grams / 100 * 10,
            "express", grams -> 1500 + grams / 100 * 25);

    // Decorator: each one wraps the next. The order decides what happens.
    static Supplier<String> retry(Supplier<String> next) {
        return () -> {
            for (int i = 1; ; i++) {
                try { return next.get(); } catch (RuntimeException e) { if (i == 3) throw e; }
            }
        };
    }
    static Supplier<String> count(Supplier<String> next, int[] calls) {
        return () -> { calls[0]++; return next.get(); };
    }
    static Supplier<String> failsTwice() {
        int[] n = {0};
        return () -> { if (++n[0] < 3) throw new IllegalStateException("try again"); return "ok"; };
    }

    // Singleton: a class with a private constructor, and an enum
    static class Classic implements Serializable {
        static final Classic INSTANCE = new Classic();
        private Classic() {}
    }
    enum Single { INSTANCE }

    static Object copy(Object o) throws Exception {
        var bytes = new ByteArrayOutputStream();
        try (var out = new ObjectOutputStream(bytes)) { out.writeObject(o); }
        try (var in = new ObjectInputStream(new ByteArrayInputStream(bytes.toByteArray()))) { return in.readObject(); }
    }

    // Observer: a listener that is never removed stays in memory
    static class Bus {
        final List<Consumer<String>> listeners = new ArrayList<>();
        void publish(String e) { listeners.forEach(l -> l.accept(e)); }
    }

    public static void main(String[] args) throws Exception {
        System.out.println("strategy:  express, 2 kg = " + SHIPPING.get("express").applyAsInt(2000));

        int[] outside = {0}, inside = {0};
        count(retry(failsTwice()), outside).get();
        retry(count(failsTwice(), inside)).get();
        System.out.println("decorator: count around retry = " + outside[0] + ", retry around count = " + inside[0]);

        System.out.println("singleton: class still the same after a copy? " + (copy(Classic.INSTANCE) == Classic.INSTANCE)
                + ", enum? " + (copy(Single.INSTANCE) == Single.INSTANCE));

        var bus = new Bus();
        var seen = new ArrayList<String>();
        bus.listeners.add(e -> { throw new IllegalStateException("mail server down"); });
        bus.listeners.add(seen::add);
        try { bus.publish("order paid"); } catch (IllegalStateException e) {
            System.out.println("observer:  first listener failed, the second one saw " + seen);
        }
    }
}
