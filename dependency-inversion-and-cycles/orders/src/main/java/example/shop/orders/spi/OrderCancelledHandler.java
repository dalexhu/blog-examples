package example.shop.orders.spi;

/**
 * What orders needs from a module above it, in the words of orders.
 * Called synchronously. An exception stops the cancellation.
 */
public interface OrderCancelledHandler {
    void orderCancelled(String orderId);
}
