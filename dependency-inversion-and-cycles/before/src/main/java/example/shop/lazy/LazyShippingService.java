package example.shop.lazy;

public class LazyShippingService {
    public LazyShippingService(LazyOrderService orders) {
    }

    protected LazyShippingService() {   // for the proxy
    }
}
