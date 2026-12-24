import java.util.*;
import java.util.concurrent.CopyOnWriteArrayList;
import java.util.function.*;

/** Observer and Mediator: who hears about a change, how often, and in which order. */
public class Events {
    static class Topic<T> {
        final List<Consumer<T>> listeners;
        Topic(List<Consumer<T>> listeners) { this.listeners = listeners; }
        void add(Consumer<T> l) { listeners.add(l); }
        void remove(Consumer<T> l) { listeners.remove(l); }
        /** Adds a listener and returns what removes it again. */
        Runnable subscribe(Consumer<T> l) { listeners.add(l); return () -> listeners.remove(l); }
        void publish(T event) { for (var l : listeners) l.accept(event); }
    }
    static <T> Topic<T> topic() { return new Topic<>(new CopyOnWriteArrayList<>()); }

    static class Page {
        static int refreshed;
        void refresh(String event) { refreshed++; }
    }

    // ---- Two fields that keep each other up to date
    static class Field {
        final Topic<Integer> changed = topic();
        final boolean onlyIfDifferent;
        int value;
        Field(boolean onlyIfDifferent) { this.onlyIfDifferent = onlyIfDifferent; }
        void set(int v) {
            if (onlyIfDifferent && v == value) return;
            value = v;
            changed.publish(v);
        }
    }
    static String linked(boolean onlyIfDifferent) {
        Field cents = new Field(onlyIfDifferent), dollars = new Field(onlyIfDifferent);
        cents.changed.add(c -> dollars.set(c / 100));
        dollars.changed.add(d -> cents.set(d * 100));
        return outcome(() -> { dollars.set(5); return dollars.value + " dollars, " + cents.value + " cents"; });
    }

    // ---- An order form: tax depends on the country, the total depends on the tax
    static class Form { int net = 100, tax = 5, total = 105; }
    static int taxFor(String country) { return country.equals("DE") ? 19 : 5; }
    static int byListeners(boolean taxFirst) {
        var form = new Form();
        Topic<String> country = topic();
        Consumer<String> tax = c -> form.tax = taxFor(c), total = c -> form.total = form.net + form.tax;
        if (taxFirst) { country.add(tax); country.add(total); } else { country.add(total); country.add(tax); }
        country.publish("DE");
        return form.total;
    }
    static class FormMediator {
        final Form form = new Form();
        void countryChanged(String country) {
            form.tax = taxFor(country);
            form.total = form.net + form.tax;
        }
    }

    static String outcome(Supplier<String> s) {
        try { return s.get(); } catch (RuntimeException | StackOverflowError e) { return e.getClass().getSimpleName(); }
    }

    public static void main(String[] args) {
        System.out.println("== open the same page three times, then one event arrives");
        for (boolean cleanUp : new boolean[]{false, true}) {
            Page.refreshed = 0;
            Topic<String> orders = topic();
            for (int i = 1; i <= 3; i++) {
                var stop = orders.subscribe(new Page()::refresh);
                if (cleanUp && i < 3) stop.run();                  // the page is closed
            }
            orders.publish("order 7");
            System.out.println((cleanUp ? "unsubscribes on close: " : "never unsubscribes:    ") + Page.refreshed + " refreshes");
        }

        System.out.println("== listeners left after removing one");
        var page = new Page();
        Topic<String> a = topic(), b = topic();
        a.add(page::refresh);
        a.remove(page::refresh);
        System.out.println("remove(page::refresh):     " + a.listeners.size());
        b.subscribe(page::refresh).run();
        System.out.println("what subscribe() returned: " + b.listeners.size());

        System.out.println("== a listener that removes itself");
        for (List<Consumer<String>> list : List.<List<Consumer<String>>>of(new ArrayList<>(), new CopyOnWriteArrayList<>())) {
            var t = new Topic<>(list);
            Runnable[] stop = new Runnable[1];
            stop[0] = t.subscribe(e -> stop[0].run());
            t.add(e -> { });
            t.add(e -> { });
            System.out.println(list.getClass().getSimpleName() + ": " + outcome(() -> { t.publish("x"); return "works, " + t.listeners.size() + " left"; }));
        }

        System.out.println("== two fields that update each other");
        System.out.println("always tell the other one: " + linked(false));
        System.out.println("only if it has changed:    " + linked(true));

        System.out.println("== the country changes to DE: 100 + 19");
        System.out.println("listeners, tax first:   " + byListeners(true));
        System.out.println("listeners, total first: " + byListeners(false));
        var mediator = new FormMediator();
        mediator.countryChanged("DE");
        System.out.println("mediator:               " + mediator.form.total);
    }
}
