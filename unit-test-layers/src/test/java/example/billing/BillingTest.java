package example.billing;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.util.List;
import java.util.Set;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

/** Layer 3: both pricings are mocks. No amounts are calculated here, only who was asked. */
@ExtendWith(MockitoExtension.class)
class BillingTest {
    @Mock Pricing standard;
    @Mock Pricing contract;
    final Order a = new Order("A", "standard", "USD", 1);
    final Order b = new Order("B", "contract", "CAD", 1);

    @BeforeEach
    void whoSupportsWhat() {
        lenient().when(standard.supports(a)).thenReturn(true);
        lenient().when(contract.supports(b)).thenReturn(true);
    }

    @Test
    void eachOrderGoesToItsOwnPricing() {
        new Billing(List.of(standard, contract)).bill(List.of(b));
        verify(contract).price(b);
        verify(standard, never()).price(any());
    }

    @Test
    void oneBadOrderDoesNotStopTheOthers() {
        when(standard.price(a)).thenThrow(new IllegalStateException("no rate"));
        when(contract.price(b)).thenReturn(7L);
        var result = new Billing(List.of(standard, contract)).bill(List.of(a, b));
        assertEquals(Set.of("A"), result.failed());
        assertEquals(7L, result.billed().get("B"));
    }
}
