package example.shop.shipping;

import example.shop.orders.OrderService;
import org.springframework.stereotype.Service;

@Service
public class ShippingService {
    private final OrderService orders;

    public ShippingService(OrderService orders) {
        this.orders = orders;
    }

    public void ship(String orderId) {
        if (!orders.isPaid(orderId)) throw new IllegalStateException("not paid");
    }

    public void cancelFor(String orderId) {
    }
}
