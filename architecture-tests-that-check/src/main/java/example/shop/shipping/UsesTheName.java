package example.shop.shipping;

/** Finds the class by its name while running. */
public class UsesTheName {
    public Object load() throws Exception {
        return Class.forName("example.shop.orders.OrderTable").getDeclaredConstructor().newInstance();
    }
}
