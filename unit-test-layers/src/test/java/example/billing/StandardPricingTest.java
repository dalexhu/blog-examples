package example.billing;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.Mockito.when;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

/** Layer 2: the rate is a mock, the rest is real. One amount is enough: the edges are tested in DiscountTest. */
@ExtendWith(MockitoExtension.class)
class StandardPricingTest {
    @Mock Rates rates;

    @Test
    void convertsThenTakesTheDiscountOff() {
        when(rates.today("USD")).thenReturn(1.5);
        assertEquals(27_000, new StandardPricing(rates).price(new Order("A", "standard", "USD", 20_000)));
    }

    @Test
    void withoutARateThereIsNoPrice() {
        when(rates.today("EUR")).thenReturn(null);   // say it: see the next test
        assertThrows(IllegalStateException.class,
                () -> new StandardPricing(rates).price(new Order("A", "standard", "EUR", 20_000)));
    }

    @Test
    void aMockThatWasToldNothingAnswersZero() {
        assertEquals(0.0, rates.today("EUR"));   // not null, although the real one would say null
    }
}
