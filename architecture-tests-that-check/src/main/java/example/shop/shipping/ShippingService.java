package example.shop.shipping;

/** Does it right: asks the service of orders. */
public class ShippingService {
    public String send(String id) { return "sent " + new example.shop.orders.OrderService().find(id); }
}
