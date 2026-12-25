package example.shop.orders;

/** Belongs to orders. Nobody else should use it. */
public class OrderTable {
    public static final String NAME = "orders";
    /** Also static final, but not a compile-time constant: the value is only known at run time. */
    public static final String SCHEMA = String.valueOf("shop");

    public String find(String id) { return "order " + id; }
}
