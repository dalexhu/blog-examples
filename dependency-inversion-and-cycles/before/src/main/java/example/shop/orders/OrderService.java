package example.shop.orders;

import example.shop.shipping.ShippingService;
import org.springframework.stereotype.Service;

@Service
public class OrderService {
    private final ShippingService shipping;

    public OrderService(ShippingService shipping) {
        this.shipping = shipping;
    }

    public void cancel(String orderId) {
        shipping.cancelFor(orderId);
    }

    public boolean isPaid(String orderId) {
        return true;
    }
}
