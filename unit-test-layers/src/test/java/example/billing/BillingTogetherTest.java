package example.billing;

import static org.junit.jupiter.api.Assertions.assertEquals;

import java.util.List;
import java.util.Map;
import java.util.Set;
import org.junit.jupiter.api.Test;

/** The three layers with nothing mocked between them. Only the outside, the rates, is made up. */
class BillingTogetherTest {
    @Test
    void theLayersAgree() {
        Rates rates = Map.of("USD", 1.5)::get;
        var billing = new Billing(List.of(new StandardPricing(rates), new ContractPricing()));
        var result = billing.bill(List.of(
                new Order("A", "standard", "USD", 20_000),
                new Order("B", "contract", "CAD", 20_000),
                new Order("C", "standard", "EUR", 20_000)));
        assertEquals(Map.of("A", 27_000L, "B", 20_000L), result.billed());
        assertEquals(Set.of("C"), result.failed());
    }
}
