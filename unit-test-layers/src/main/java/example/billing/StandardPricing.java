package example.billing;

/** Layer 2: a calculation that needs one other thing, the exchange rate. */
public class StandardPricing implements Pricing {
    private final Rates rates;

    public StandardPricing(Rates rates) { this.rates = rates; }

    @Override public boolean supports(Order order) { return order.kind().equals("standard"); }

    @Override public long price(Order order) {
        Double rate = rates.today(order.currency());
        if (rate == null) throw new IllegalStateException("no rate for " + order.currency());
        long own = Math.round(order.cents() * rate);
        return own - own * Discount.percent(own) / 100;
    }
}
