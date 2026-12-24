package example.shop.orders.controller;

import example.shop.orders.service.OrderService;

public class OrderController {
    private final OrderService orders = new OrderService();

    public String get(int id) {
        return orders.describe(id);
    }
}
