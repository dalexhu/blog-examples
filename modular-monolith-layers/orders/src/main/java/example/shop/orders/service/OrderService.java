package example.shop.orders.service;

import example.shop.foundation.Money;
import example.shop.org.service.UserService;
import example.shop.orders.domain.Order;
import example.shop.orders.mapper.OrderMapper;

public class OrderService {
    private final OrderMapper orders = new OrderMapper();
    private final UserService users = new UserService();   // another module: its service, never its mapper

    public Order get(int id) {
        return orders.selectById(id);
    }

    public String describe(int id) {
        Order order = get(id);
        return "order " + id + ", " + users.nameOf(order.userId()) + ", " + Money.format(order.cents());
    }
}
