import java.util.*;
import java.util.function.*;

/** Chain of Responsibility, Command and Memento: requests that are passed on, stored and undone. */
public class Requests {
    // ---- Chain: approvals
    record Step(String name, IntPredicate accepts) {}
    static String approve(List<Step> chain, int amount) {
        for (var s : chain) if (s.accepts().test(amount)) return s.name();
        return null;
    }
    static String approveOrFail(List<Step> chain, int amount) {
        var name = approve(chain, amount);
        if (name == null) throw new IllegalStateException("nobody is responsible for " + amount);
        return name;
    }

    // ---- Chain: filters around a request
    interface Next { String handle(String user); }
    interface Filter { String handle(String user, Next next); }
    static Next chain(List<Filter> filters, Next end) {
        Next next = end;
        for (var f : filters.reversed()) { var after = next; next = user -> f.handle(user, after); }
        return next;
    }

    // ---- Command
    static class Item { int price = 100; }
    record Charge(String id, int amount) {}

    // ---- Memento
    static class Drawing {
        List<String> shapes = new ArrayList<>();
        List<String> shared() { return shapes; }
        List<String> copied() { return List.copyOf(shapes); }
        void restore(List<String> saved) { shapes = new ArrayList<>(saved); }
    }
    static class History<T> {
        private final Deque<T> undo = new ArrayDeque<>(), redo = new ArrayDeque<>();
        private final int max;
        History(int max) { this.max = max; }
        void before(T state) { undo.push(state); if (undo.size() > max) undo.removeLast(); redo.clear(); }
        T undo(T now) { if (undo.isEmpty()) return now; redo.push(now); return undo.pop(); }
        T redo(T now) { if (redo.isEmpty()) return now; undo.push(now); return redo.pop(); }
    }

    static String outcome(Supplier<?> s) {
        try { return String.valueOf(s.get()); } catch (RuntimeException e) { return e.getClass().getSimpleName() + ": " + e.getMessage(); }
    }

    public static void main(String[] args) {
        System.out.println("== chain: who approves it?");
        var gap = List.of(new Step("team lead", a -> a < 1000), new Step("manager", a -> a > 1000 && a <= 5000));
        for (int amount : new int[]{999, 1000, 1001}) System.out.println(amount + " -> " + approve(gap, amount));
        System.out.println("with an end:  " + outcome(() -> approveOrFail(gap, 1000)));

        System.out.println("== chain: the order of filters");
        var log = new ArrayList<String>();
        Filter logging = (user, next) -> { var r = next.handle(user); log.add(user + " " + r); return r; };
        Filter login = (user, next) -> user.equals("ann") ? next.handle(user) : "401";
        for (var filters : List.of(List.of(login, logging), List.of(logging, login))) {
            log.clear();
            var app = chain(filters, user -> "200");
            app.handle("ann"); app.handle("mallory");
            System.out.println((filters.get(0) == login ? "login, then log: " : "log, then login: ") + log);
        }
        Filter forgetful = (user, next) -> { next.handle(user); return null; };
        System.out.println("a filter that drops the answer: " + chain(List.of(forgetful), user -> "200").handle("ann"));

        System.out.println("== command: stored now, run later");
        var item = new Item();
        var queue = new ArrayDeque<Supplier<String>>();
        int priceNow = item.price;
        queue.add(() -> "reads the object: " + item.price);
        queue.add(() -> "holds the value:  " + priceNow);
        item.price = 130;
        queue.forEach(c -> System.out.println(c.get()));

        System.out.println("== command: delivered twice");
        var charge = new Charge("order-7", 50);
        int[] total = {0, 0};
        var done = new HashSet<String>();
        for (var c : List.of(charge, charge)) {
            total[0] += c.amount();
            if (done.add(c.id())) total[1] += c.amount();
        }
        System.out.println("without an id: " + total[0] + ", with an id: " + total[1]);

        System.out.println("== undo a price rise of 10 %");
        int before = 100, raised = before * 110 / 100;
        System.out.println("take 10 % off again: " + raised * 90 / 100);
        System.out.println("put the old one back: " + before);

        System.out.println("== memento");
        for (boolean copy : new boolean[]{false, true}) {
            var d = new Drawing();
            d.shapes.add("circle");
            var saved = copy ? d.copied() : d.shared();
            d.shapes.add("square");
            d.restore(saved);
            System.out.println((copy ? "saved a copy:      after" : "saved a reference: after") + " undo " + d.shapes);
        }
        var h = new History<String>(100);
        String text = "a";
        h.before(text); text = "ab";
        h.before(text); text = "abc";
        text = h.undo(text);
        System.out.print("undo -> " + text);
        System.out.print(", redo -> " + (text = h.redo(text)));
        text = h.undo(text); h.before(text); text = "abX";
        System.out.println(", undo and type X, redo -> " + h.redo(text));
    }
}
