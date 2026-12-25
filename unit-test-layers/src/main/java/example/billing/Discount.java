package example.billing;

/** Layer 1: nothing but a rule. */
public final class Discount {
    private Discount() {}

    public static int percent(long cents) {
        if (cents < 0) throw new IllegalArgumentException("negative amount");
        if (cents >= 50_000) return 15;
        if (cents >= 10_000) return 10;
        return 0;
    }
}
