package example.reports;

import java.util.List;
import org.springframework.context.ApplicationContext;
import org.springframework.stereotype.Component;

/** Picks the implementation for this customer, or the default. */
@Component
public class CustomerStrategies {
    private final ApplicationContext context;
    private final CustomerProfile customer;

    CustomerStrategies(ApplicationContext context, CustomerProfile customer) {
        this.context = context;
        this.customer = customer;
    }

    public <T> T pick(Class<T> type) {
        List<T> all = List.copyOf(context.getBeansOfType(type).values());
        return one(type, all.stream().filter(s -> customer.code().equals(target(s))).toList(),
                all.stream().filter(s -> target(s) == null).toList());
    }

    private static <T> T one(Class<T> type, List<T> own, List<T> defaults) {
        List<T> found = own.isEmpty() ? defaults : own;
        if (found.size() != 1) throw new IllegalStateException(found.size() + " candidates for " + type.getSimpleName());
        return found.get(0);
    }

    private static String target(Object strategy) {
        ForCustomer mark = strategy.getClass().getAnnotation(ForCustomer.class);
        return mark == null ? null : mark.value();
    }
}
