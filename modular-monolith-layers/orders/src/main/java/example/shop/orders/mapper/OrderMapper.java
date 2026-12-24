package example.shop.orders.mapper;

import example.shop.orders.domain.Order;

public class OrderMapper {
    public Order selectById(int id) {
        return new Order(id, 7, 4200);
    }
}
