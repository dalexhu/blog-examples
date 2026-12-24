package example.shop.shipping;

import example.shop.orders.OrderService;
import org.springframework.stereotype.Service;

@Service
public class ShippingService {
    private final OrderService orders;      // downwards: a plain call
    private final ShipmentStore shipments;

    public ShippingService(OrderService orders, ShipmentStore shipments) {
        this.orders = orders;
        this.shipments = shipments;
    }

    public void ship(String orderId) {
        if (!"PAID".equals(orders.status(orderId))) throw new IllegalStateException("not paid");
        shipments.add(orderId);
    }
}
