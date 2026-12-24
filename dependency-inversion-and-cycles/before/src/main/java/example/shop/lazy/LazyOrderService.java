package example.shop.lazy;

import org.springframework.context.annotation.Lazy;

/** The usual quick fix: Spring injects a proxy, so the application starts. The cycle is still there. */
public class LazyOrderService {
    public LazyOrderService(@Lazy LazyShippingService shipping) {
    }
}
