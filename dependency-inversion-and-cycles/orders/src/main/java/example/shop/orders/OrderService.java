package example.shop.orders;

import example.shop.orders.spi.OrderCancelledHandler;
import java.util.HashMap;
import java.util.Map;
import org.springframework.stereotype.Service;

@Service
public class OrderService {
    private final OrderCancelledHandler cancelled;
    private final Map<String, String> status = new HashMap<>();

    public OrderService(OrderCancelledHandler cancelled) {
        this.cancelled = cancelled;
    }

    public void place(String orderId) {
        status.put(orderId, "PAID");
    }

    public String status(String orderId) {
        return status.get(orderId);
    }

    /** If the handler refuses, the order stays as it was. With a database this is one transaction. */
    public void cancel(String orderId) {
        cancelled.orderCancelled(orderId);
        status.put(orderId, "CANCELLED");
    }
}
