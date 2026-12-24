package example.shop.shipping;

import java.util.HashSet;
import java.util.Set;
import org.springframework.stereotype.Repository;

@Repository
public class ShipmentStore {
    private final Set<String> shipped = new HashSet<>();

    void add(String orderId) {
        shipped.add(orderId);
    }

    boolean contains(String orderId) {
        return shipped.contains(orderId);
    }
}
