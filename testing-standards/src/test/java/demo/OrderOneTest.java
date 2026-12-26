package demo;

import static org.junit.jupiter.api.Assertions.*;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;

/** Relies on a row that happens to be in the shared development database. */
@SpringBootTest
class OrderOneTest {
    @Autowired App.Orders orders;

    @Test
    void readsOrderOne() { assertEquals(1, orders.find(1).id()); }
}
