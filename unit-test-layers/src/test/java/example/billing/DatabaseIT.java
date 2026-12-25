package example.billing;

import org.junit.jupiter.api.Nested;
import org.junit.jupiter.api.Test;

/** Stands for a test that needs a database. "mvn test" must not run it. */
class DatabaseIT {
    @Test
    void readsOrders() {}

    @Nested
    class SaveTests {
        @Test
        void savesAnOrder() {}
    }
}
