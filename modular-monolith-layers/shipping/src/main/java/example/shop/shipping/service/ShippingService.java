package example.shop.shipping.service;

import example.shop.orders.service.OrderService;

public class ShippingService {
    private final OrderService orders = new OrderService();

    public String ship(int orderId) {
        return "shipping order " + orders.get(orderId).id();
    }
}
