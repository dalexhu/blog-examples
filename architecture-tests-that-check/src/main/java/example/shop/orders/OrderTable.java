package example.shop.orders;

/** Belongs to orders. Nobody else should use it. */
public class OrderTable {
    public static final String NAME = "orders";

    public String find(String id) { return "order " + id; }
}
