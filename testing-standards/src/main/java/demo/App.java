package demo;

import java.util.*;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.jdbc.support.GeneratedKeyHolder;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.*;
import org.springframework.transaction.event.TransactionalEventListener;

@SpringBootApplication
@EnableMethodSecurity
public class App {
    public record Order(Integer id, String item, String note) {}

    public record OrderCreated(int id, String customer) {}

    App() { System.out.println("CONTEXT STARTED"); }

    @Component
    public static class Orders {
        private final JdbcClient db;
        private final Stock stock;
        private final ApplicationEventPublisher events;

        Orders(JdbcClient db, Stock stock, ApplicationEventPublisher events) {
            this.db = db;
            this.stock = stock;
            this.events = events;
        }

        @Transactional  // create
        public Order create(String customer, String item, String note) {
            stock.take(item);
            var key = new GeneratedKeyHolder();
            db.sql("insert into orders (item, note) values (?, ?)").params(item, note).update(key, "id");
            var id = key.getKey().intValue();
            events.publishEvent(new OrderCreated(id, customer));
            return new Order(id, item, note);
        }

        public Order find(int id) {
            return db.sql("select id, item, note from orders where id = ?").param(id).query(Order.class).single();
        }

        @PreAuthorize("hasRole('ADMIN')")
        public void delete(int id) { db.sql("delete from orders where id = ?").param(id).update(); }
    }

    /** Must never run on its own: without the order, the stock would be wrong. */
    @Component
    public static class Stock {
        private final JdbcClient db;

        Stock(JdbcClient db) { this.db = db; }

        @Transactional(propagation = Propagation.MANDATORY)
        public void take(String item) { db.sql("update stock set amount = amount - 1 where item = ?").param(item).update(); }
    }

    /** Sends a mail once the order is really saved. */
    @Component
    public static class Mails {
        public final List<String> sent = new ArrayList<>();

        @TransactionalEventListener
        public void on(OrderCreated e) { sent.add("to " + e.customer() + ": order " + e.id()); }
    }
}
