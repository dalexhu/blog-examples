import java.math.BigDecimal;
import java.util.*;
import java.util.function.Supplier;
import lombok.Builder;

/** Factory, Builder and Prototype: what goes wrong when objects are created. */
public class Creating {
    // ---- Too many parameters of the same type
    record Transfer(String from, String to, BigDecimal amount) {}
    record Account(String number) {}
    record SafeTransfer(Account from, Account to, BigDecimal amount) {
        SafeTransfer {
            Objects.requireNonNull(from, "from");
            Objects.requireNonNull(to, "to");
            if (amount.signum() <= 0) throw new IllegalArgumentException("amount must be positive");
        }
        static Builder builder() { return new Builder(); }
        static class Builder {
            private Account from, to;
            private BigDecimal amount;
            Builder from(String n) { from = new Account(n); return this; }
            Builder to(String n) { to = new Account(n); return this; }
            Builder amount(String a) { amount = new BigDecimal(a); return this; }
            SafeTransfer build() { return new SafeTransfer(from, to, amount); }
        }
    }

    // ---- A builder that shares its list with what it built
    static class Mail {
        final List<String> to;
        Mail(List<String> to, boolean copy) { this.to = copy ? List.copyOf(to) : to; }
    }
    static class MailBuilder {
        private final List<String> to = new ArrayList<>();
        MailBuilder to(String a) { to.add(a); return this; }
        Mail build(boolean copy) { return new Mail(to, copy); }
    }

    // ---- Lombok's builder and default values
    @Builder static class Plain { int retries = 3; }
    @Builder static class WithDefault { @Builder.Default int retries = 3; }

    // ---- A factory that hands out the same object every time
    static class CsvExporter {
        private final StringBuilder out = new StringBuilder();
        String export(String row) { return out.append(row).append(';').toString(); }
    }

    // ---- Prototype: clone() copies one level
    static class Template implements Cloneable {
        String title = "Invoice";
        List<String> lines = new ArrayList<>(List.of("logo"));
        @Override public Template clone() {
            try { return (Template) super.clone(); } catch (CloneNotSupportedException e) { throw new AssertionError(e); }
        }
    }

    static String outcome(Supplier<?> s) {
        try { return String.valueOf(s.get()); }
        catch (RuntimeException e) { return e.getClass().getSimpleName() + ": " + e.getMessage(); }
    }

    public static void main(String[] args) {
        System.out.println("== builder");
        String customer = "customer-1", shop = "shop-9";
        System.out.println("swapped arguments compile: " + new Transfer(shop, customer, BigDecimal.TEN));
        System.out.println("forgot to():               "
                + outcome(() -> SafeTransfer.builder().from(customer).amount("10").build()));
        for (boolean copy : new boolean[]{false, true}) {
            var builder = new MailBuilder().to("ann");
            var first = builder.build(copy);
            builder.to("bob").build(copy);
            System.out.println((copy ? "list copied:               " : "list shared:               ") + "first mail goes to " + first.to);
        }
        System.out.println("Lombok, retries = 3:       " + Plain.builder().build().retries);
        System.out.println("with @Builder.Default:     " + WithDefault.builder().build().retries);

        System.out.println("== factory");
        Map<String, CsvExporter> objects = Map.of("csv", new CsvExporter());
        Map<String, Supplier<CsvExporter>> recipes = Map.of("csv", CsvExporter::new);
        objects.get("csv").export("ann");
        System.out.println("map of objects, 2nd export:   " + objects.get("csv").export("bob"));
        recipes.get("csv").get().export("ann");
        System.out.println("map of suppliers, 2nd export: " + recipes.get("csv").get().export("bob"));

        System.out.println("== prototype");
        var original = new Template();
        var copy = original.clone();
        copy.title = "Reminder";
        copy.lines.add("second notice");
        System.out.println("original after editing the clone: " + original.title + ", " + original.lines);
    }
}
