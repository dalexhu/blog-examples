package example.app;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

import org.junit.jupiter.api.Test;

class InvoiceTest {
    @Test
    void addsTheTax() {
        assertEquals(1050, new Invoice(1000).total());
    }

    @Test
    void refusesNegativeAmounts() {
        var invoice = new Invoice(-1);
        assertThrows(IllegalArgumentException.class, invoice::total);
    }
}
