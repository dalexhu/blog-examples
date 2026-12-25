package shop.service.composite;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import shop.service.basic.OrderService;
import shop.service.basic.StockService;

/** One job, several tables: the transaction starts here. */
@Service
public class CheckoutManagerService {
    private final StockService stock;
    private final OrderService orders;

    CheckoutManagerService(StockService stock, OrderService orders) {
        this.stock = stock;
        this.orders = orders;
    }

    @Transactional
    public void checkout(long customerId, long itemId, int qty) {
        stock.take(itemId, qty);
        orders.create(customerId, itemId, qty);
    }
}
