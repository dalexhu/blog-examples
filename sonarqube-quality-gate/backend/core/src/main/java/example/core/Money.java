package example.core;

/** Has no test in its own module. The tests of "app" go through it. */
public final class Money {
    private Money() {
    }

    public static long withTax(long cents, int percent) {
        if (cents < 0) {
            throw new IllegalArgumentException("negative amount");
        }
        return cents + Math.round(cents * percent / 100.0);
    }
}
