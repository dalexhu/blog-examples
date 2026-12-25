package example.billing;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;

/** Layer 1: no mocks, every edge. */
class DiscountTest {
    @ParameterizedTest
    @CsvSource({"0,0", "9999,0", "10000,10", "10001,10", "49999,10", "50000,15", "900000,15"})
    void everyEdge(long cents, int percent) {
        assertEquals(percent, Discount.percent(cents));
    }

    @Test
    void refusesNegativeAmounts() {
        assertThrows(IllegalArgumentException.class, () -> Discount.percent(-1));
    }
}
