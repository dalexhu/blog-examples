package example.shop.billing.service;

import example.shop.foundation.Money;
import example.shop.orders.service.OrderService;

public class InvoiceService {
    private final OrderService orders = new OrderService();

    public String invoice(int orderId) {
        return "invoice " + Money.format(orders.get(orderId).cents());
    }
}
