package example.app;

import example.core.Money;

public record Invoice(long cents) {
    public long total() {
        return Money.withTax(cents, 5);
    }
}
