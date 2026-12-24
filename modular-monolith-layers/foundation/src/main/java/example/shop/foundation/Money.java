package example.shop.foundation;

public final class Money {
    private Money() {}

    public static String format(long cents) {
        return "$" + cents / 100;
    }
}
