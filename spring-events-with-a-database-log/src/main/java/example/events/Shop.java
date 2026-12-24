package example.events;

import java.sql.Statement;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.support.GeneratedKeyHolder;
import org.springframework.stereotype.Component;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * order-placed    -> reserve-stock
 *                 -> issue-invoice -> invoice-issued -> mail-invoice
 */
@Configuration
class Shop {

    @Component
    static class Orders {
        private final JdbcTemplate db;
        private final EventLog events;

        Orders(JdbcTemplate db, EventLog events) {
            this.db = db;
            this.events = events;
        }

        @Transactional
        public void place(String item) {
            events.publish("order-placed", String.valueOf(insert(item)));
        }

        long insert(String item) {
            var key = new GeneratedKeyHolder();
            db.update(c -> {
                var s = c.prepareStatement("INSERT INTO orders (item) VALUES (?)", Statement.RETURN_GENERATED_KEYS);
                s.setString(1, item);
                return s;
            }, key);
            return key.getKey().longValue();
        }
    }

    /** Things a rollback cannot take back: they use a transaction of their own. */
    @Component
    static class Outside {
        private final JdbcTemplate db;
        private final TransactionTemplate own;
        private final String node;

        Outside(JdbcTemplate db, PlatformTransactionManager tm, @Value("${events.node}") String node) {
            this.db = db;
            this.node = node;
            this.own = new TransactionTemplate(tm);
            this.own.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRES_NEW);
        }

        void mail(String orderId) {
            own.executeWithoutResult(s -> db.update("INSERT INTO mail (order_id) VALUES (?)", orderId));
        }

        void started(long eventId, String handler) {
            own.executeWithoutResult(s -> db.update("INSERT INTO started VALUES (?, ?, ?)", eventId, handler, node));
        }
    }

    @Bean
    EventHandler reserveStock(JdbcTemplate db, Outside outside, @Value("${demo.stock:}") String trouble) {
        return handler("reserve-stock", "order-placed", (eventId, orderId) -> {
            outside.started(eventId, "reserve-stock");
            if (trouble.equals("slow")) {
                Thread.sleep(4000);                    // longer than the claim lasts
            }
            // Not idempotent on its own. It is safe because DONE commits with it.
            db.update("UPDATE stock SET quantity = quantity - 1 WHERE item = (SELECT item FROM orders WHERE id = ?)", orderId);
            if (trouble.equals("crash")) {
                Runtime.getRuntime().halt(137);        // like kill -9: no shutdown hooks
            }
        });
    }

    @Bean
    EventHandler issueInvoice(JdbcTemplate db, Outside outside, ObjectProvider<EventLog> events) {
        return handler("issue-invoice", "order-placed", (eventId, orderId) -> {
            outside.started(eventId, "issue-invoice");
            db.update("INSERT INTO invoice (order_id) VALUES (?)", orderId);
            events.getObject().publish("invoice-issued", orderId);   // the mail needs the invoice, so it waits for it
        });
    }

    @Bean
    EventHandler mailInvoice(Outside outside, @Value("${demo.mail:up}") String mailServer) {
        return handler("mail-invoice", "invoice-issued", (eventId, orderId) -> {
            outside.started(eventId, "mail-invoice");
            if (mailServer.equals("down")) {
                throw new IllegalStateException("mail server is down");
            }
            outside.mail(orderId);
            if (mailServer.equals("crash")) {
                Runtime.getRuntime().halt(137);        // sent, but not marked as DONE
            }
        });
    }

    interface Body {
        void run(long eventId, String ref) throws Exception;
    }

    static EventHandler handler(String name, String type, Body body) {
        return new EventHandler() {
            public String name() { return name; }

            public String eventType() { return type; }

            public void handle(long eventId, String ref) {
                try {
                    body.run(eventId, ref);
                } catch (RuntimeException e) {
                    throw e;
                } catch (Exception e) {
                    throw new IllegalStateException(e);
                }
            }
        };
    }
}
