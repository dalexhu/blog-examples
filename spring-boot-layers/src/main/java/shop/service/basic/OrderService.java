package shop.service.basic;

import java.util.List;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import shop.mapper.table.OrderMapper;

@Service
public class OrderService {
    private final OrderMapper orders;

    OrderService(OrderMapper orders) {
        this.orders = orders;
    }

    @Transactional
    public void create(long customerId, long itemId, int qty) {
        if (qty < 1) {
            throw new IllegalArgumentException("at least 1");
        }
        if (qty > 10) {
            throw new IllegalArgumentException("at most 10 per order");
        }
        orders.insert(customerId, itemId, qty);
    }

    public List<OrderMapper.Order> all() {
        return orders.all();
    }
}
