/** Visitor's job, done by the compiler: every place that must handle a new type is an error until it does. */
sealed interface Payment {
    record Card(String last4) implements Payment {}
    record Transfer(String bank) implements Payment {}
    //NEW record Voucher(String code) implements Payment {}
}

class Shapes {
    static String label(Payment p) {
        return switch (p) {
            case Payment.Card c -> "card ending in " + c.last4();
            case Payment.Transfer t -> "transfer from " + t.bank();
        };
    }
    public static void main(String[] args) { System.out.println("visitor:   " + label(new Payment.Card("1234"))); }
}
