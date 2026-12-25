package example.shop.shipping;

/** Reads a static final field whose value is not a compile-time constant. The class file keeps the reference. */
public class UsesTheRuntimeConstant {
    public String schema() { return example.shop.orders.OrderTable.SCHEMA; }
}
