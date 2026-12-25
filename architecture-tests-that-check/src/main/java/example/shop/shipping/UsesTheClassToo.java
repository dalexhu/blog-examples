package example.shop.shipping;

/** Written later, with the same shortcut. */
public class UsesTheClassToo {
    public String find(String id) { return new example.shop.orders.OrderTable().find(id); }
}
