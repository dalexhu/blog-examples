package example.shop.shipping;

import example.shop.orders.spi.OrderCancelledHandler;
import org.springframework.stereotype.Component;

/**
 * Upwards: implements the interface that orders declares.
 * It uses the store, not ShippingService: ShippingService needs OrderService, which needs this class,
 * and the beans would form a cycle again although the modules do not.
 */
@Component
public class StopShipmentOnCancel implements OrderCancelledHandler {
    private final ShipmentStore shipments;

    public StopShipmentOnCancel(ShipmentStore shipments) {
        this.shipments = shipments;
    }

    @Override
    public void orderCancelled(String orderId) {
        if (shipments.contains(orderId)) throw new IllegalStateException("already shipped");
    }
}
