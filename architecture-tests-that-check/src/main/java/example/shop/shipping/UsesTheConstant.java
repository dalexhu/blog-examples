package example.shop.shipping;

/** Reads a constant. The compiler copies the value, and the class file no longer mentions OrderTable. */
public class UsesTheConstant {
    public String table() { return example.shop.orders.OrderTable.NAME; }
}
