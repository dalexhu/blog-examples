package shop.shortcuts.controller;

import org.springframework.stereotype.Controller;

import shop.service.basic.OrderService;
import shop.service.basic.StockService;

/** Not a wrong arrow, but the coordinating is done here, so there is no common transaction. */
@Controller
public class TwoCallsController {
    private final StockService stock;
    private final OrderService orders;

    TwoCallsController(StockService stock, OrderService orders) {
        this.stock = stock;
        this.orders = orders;
    }

    public void post(long customerId, long itemId, int qty) {
        stock.take(itemId, qty);
        orders.create(customerId, itemId, qty);
    }
}
