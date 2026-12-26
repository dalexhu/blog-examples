package demo;

import static org.junit.jupiter.api.Assertions.*;

import org.junit.jupiter.api.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.security.test.context.support.WithMockUser;
import org.springframework.transaction.annotation.Transactional;

/** Follows the standard: one user with every role for the class, and a rollback after every test. */
@SpringBootTest
@Transactional
@WithMockUser(username = "testuser", roles = {"USER", "ADMIN"})
class AsWrittenTest {
    @Autowired App.Orders orders;
    @Autowired App.Mails mails;

    @Test
    void createsAnOrder() {
        var order = orders.create("ann", "cup", "gift");
        assertNotNull(order.id());
        assertEquals("cup", order.item());
        assertEquals("gift", order.note());
    }

    @Test
    void deletesAnOrder() {
        var order = orders.create("ann", "cup", "gift");
        assertDoesNotThrow(() -> orders.delete(order.id()));
    }

    @AfterEach
    void show() { System.out.println("MAILS " + mails.sent.size()); }
}
