package example.reports;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import org.springframework.core.io.ClassPathResource;
import org.springframework.stereotype.Component;

/** The customer's own file if there is one, otherwise the common file of the same name. */
@Component
public class Templates {
    private final CustomerProfile customer;

    Templates(CustomerProfile customer) {
        this.customer = customer;
    }

    public String read(String name) throws IOException {
        var own = new ClassPathResource("customer/" + customer.code() + "/templates/" + name);
        return (own.exists() ? own : new ClassPathResource("templates/" + name)).getContentAsString(StandardCharsets.UTF_8);
    }
}
