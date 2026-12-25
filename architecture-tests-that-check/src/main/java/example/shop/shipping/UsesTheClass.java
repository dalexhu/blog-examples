package example.shop.shipping;

/** Goes around the service. */
public class UsesTheClass {
    public String find(String id) { return new example.shop.orders.OrderTable().find(id); }
}
