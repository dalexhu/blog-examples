package example.shop.dashboard;

import example.shop.billing.service.InvoiceService;
import example.shop.orders.service.OrderService;
import example.shop.shipping.service.ShippingService;

/** Reads every module, and no module reads it: that is why it lives at the top. */
public class DashboardService {
    public String line(int orderId) {
        return new OrderService().describe(orderId) + " | " + new InvoiceService().invoice(orderId)
                + " | " + new ShippingService().ship(orderId);
    }
}
