package demo;

import static org.junit.jupiter.api.Assertions.*;

import java.util.List;
import javax.sql.DataSource;
import org.junit.jupiter.api.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.test.context.support.WithMockUser;

/** No rollback, so the code commits as it does in production. Every test starts by cleaning up. */
@SpringBootTest
class ChangedTest {
    @Autowired App.Orders orders;
    @Autowired App.Mails mails;
    @Autowired JdbcClient db;
    @Autowired DataSource source;

    @BeforeEach
    void clean() throws Exception {
        try (var connection = source.getConnection()) {
            var url = connection.getMetaData().getURL();
            assertTrue(url != null && url.startsWith("jdbc:h2:mem:"), "refusing to delete rows outside in-memory H2");
            try (var statement = connection.createStatement()) {
                statement.executeUpdate("delete from orders");
                statement.executeUpdate("update stock set amount = 10");
            }
        }
        mails.sent.clear();
    }

    @Test
    void savesWhatWasOrdered() {
        var id = orders.create("ann", "cup", "gift").id();
        assertEquals(new App.Order(id, "cup", "gift"), orders.find(id));  // read it back
        assertEquals(9, db.sql("select amount from stock").query(Integer.class).single());
    }

    @Test
    void mailsTheCustomer() {
        var id = orders.create("ann", "cup", "gift").id();
        assertEquals(List.of("to ann: order " + id), mails.sent);
    }

    @Test
    @WithMockUser(roles = "ADMIN")
    void adminsMayDelete() { assertDoesNotThrow(() -> orders.delete(1)); }

    @Test
    @WithMockUser(roles = "USER")
    void othersMayNot() { assertThrows(AccessDeniedException.class, () -> orders.delete(1)); }
}
