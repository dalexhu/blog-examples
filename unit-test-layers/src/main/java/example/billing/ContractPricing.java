package example.billing;

/** Layer 2 as well: contract customers pay what was agreed, without a discount. */
public class ContractPricing implements Pricing {
    @Override public boolean supports(Order order) { return order.kind().equals("contract"); }

    @Override public long price(Order order) { return order.cents(); }
}
