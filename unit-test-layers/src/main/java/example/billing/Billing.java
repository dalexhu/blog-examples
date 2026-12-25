package example.billing;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.TreeSet;
import java.util.Set;

/** Layer 3: calculates nothing. Picks the right pricing, and keeps one bad order from stopping the rest. */
public class Billing {
    public record Result(Map<String, Long> billed, Set<String> failed) {}

    private final List<Pricing> pricings;

    public Billing(List<Pricing> pricings) { this.pricings = pricings; }

    public Result bill(List<Order> orders) {
        Result result = new Result(new LinkedHashMap<>(), new TreeSet<>());
        for (Order order : orders) {
            try {
                Pricing pricing = pricings.stream().filter(p -> p.supports(order)).findFirst().orElseThrow();
                result.billed().put(order.id(), pricing.price(order));
            } catch (RuntimeException e) {
                result.failed().add(order.id());
            }
        }
        return result;
    }
}
