package example.billing;

/** One way to price an order. */
public interface Pricing {
    boolean supports(Order order);

    /** In our own currency. Throws when it cannot be priced. */
    long price(Order order);
}
