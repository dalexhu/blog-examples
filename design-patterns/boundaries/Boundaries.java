import java.util.*;
import java.util.function.Supplier;

/** Adapter, Facade and Bridge: three ways to keep something at arm's length. */
public class Boundaries {
    // ---- A supplier's library: Fahrenheit, -999 for "no value", errors as a status code
    record VendorReply(int status, double[] values) {}
    static class VendorClient {
        VendorReply fetch(String station) {
            return switch (station) {
                case "north" -> new VendorReply(0, new double[]{68, -999, 50});
                case "empty" -> new VendorReply(0, new double[]{});
                default -> new VendorReply(17, new double[]{});
            };
        }
    }

    // ---- What our own code wants
    interface Thermometer { List<Double> celsius(String station); }
    static class WeatherUnavailable extends RuntimeException { WeatherUnavailable(String m) { super(m); } }

    record VendorAdapter(VendorClient client) implements Thermometer {
        public List<Double> celsius(String station) {
            var reply = client.fetch(station);
            if (reply.status() != 0) throw new WeatherUnavailable("station " + station + ", vendor status " + reply.status());
            return Arrays.stream(reply.values()).filter(v -> v != -999).mapToObj(f -> (f - 32) * 5 / 9).toList();
        }
    }
    record QuietAdapter(VendorClient client) implements Thermometer {
        public List<Double> celsius(String station) {
            try { return new VendorAdapter(client).celsius(station); } catch (WeatherUnavailable e) { return List.of(); }
        }
    }
    static class FakeThermometer implements Thermometer {
        public List<Double> celsius(String station) { return station.equals("north") ? List.of(20.0, 10.0) : List.of(); }
    }
    static String average(Thermometer t, String station) {
        var v = t.celsius(station);
        return v.isEmpty() ? "no measurements" : String.format(Locale.ROOT, "%.1f C", v.stream().mapToDouble(d -> d).average().getAsDouble());
    }
    /** The same questions for every implementation. */
    static String contract(Thermometer t) {
        var wrong = new ArrayList<String>();
        if (!t.celsius("north").equals(List.of(20.0, 10.0))) wrong.add("values");
        if (!t.celsius("empty").isEmpty()) wrong.add("empty station");
        try { t.celsius("unknown"); wrong.add("unknown station must fail"); } catch (WeatherUnavailable expected) { }
        return wrong.isEmpty() ? "keeps the contract" : "breaks it: " + wrong;
    }

    // ---- Facade
    static class Stock { int left = 10; void reserve() { left--; } void release() { left++; } }
    static class Payment { void charge() { throw new IllegalStateException("card declined"); } }
    record Checkout(Stock stock, Payment payment) {
        void placeOrder() {
            stock.reserve();
            try { payment.charge(); } catch (RuntimeException e) { stock.release(); throw e; }
        }
    }

    // ---- Bridge
    interface Channel { String send(String text); int maxLength(); }
    static Channel channel(String name, int max) {
        return new Channel() {
            public String send(String text) { return name + ": " + (text.length() > max ? text.substring(0, max) : text); }
            public int maxLength() { return max; }
        };
    }
    record Reminder(Channel via, boolean knowsLimit) {
        String send(String link) {
            String longText = "Your appointment is tomorrow at nine. Cancel here: " + link;
            return via.send(knowsLimit && longText.length() > via.maxLength() ? "Tomorrow 9:00. Cancel: " + link : longText);
        }
    }

    static String outcome(Supplier<String> s) {
        try { return s.get(); } catch (RuntimeException e) { return e.getClass().getSimpleName() + ": " + e.getMessage(); }
    }

    public static void main(String[] args) {
        var client = new VendorClient();
        System.out.println("== adapter");
        double raw = Arrays.stream(client.fetch("north").values()).average().orElseThrow();
        System.out.printf(Locale.ROOT, "average of the raw values: %.1f%n", raw);
        System.out.println("through the adapter:       " + average(new VendorAdapter(client), "north"));
        System.out.println("vendor down, hidden:       " + outcome(() -> average(new QuietAdapter(client), "south")));
        System.out.println("vendor down, reported:     " + outcome(() -> average(new VendorAdapter(client), "south")));
        System.out.println("contract, adapter: " + contract(new VendorAdapter(client)));
        System.out.println("contract, fake:    " + contract(new FakeThermometer()));

        System.out.println("== facade: the card is declined");
        var byHand = new Stock();
        outcome(() -> { byHand.reserve(); new Payment().charge(); return ""; });
        System.out.println("steps done by the caller: " + byHand.left + " of 10 left");
        var stock = new Stock();
        outcome(() -> { new Checkout(stock, new Payment()).placeOrder(); return ""; });
        System.out.println("through the facade:       " + stock.left + " of 10 left");

        System.out.println("== bridge: one message, two channels");
        for (boolean knows : new boolean[]{false, true})
            for (var c : List.of(channel("mail", 1000), channel("sms", 60)))
                System.out.println((knows ? "asks for the limit, " : "ignores the limit,  ") + new Reminder(c, knows).send("https://example.com/c/8431"));
    }
}
