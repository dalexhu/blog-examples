package demo;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.WebApplicationType;
import org.springframework.boot.autoconfigure.EnableAutoConfiguration;
import org.springframework.context.annotation.*;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.transaction.annotation.*;

/** An order is saved, the notification fails, the exception is caught. Is the order still there? */
@Configuration
@EnableAutoConfiguration
@Import({Transactions.Orders.class, Transactions.Notifications.class})
public class Transactions {
    static class Notifications {
        void plain() { throw new IllegalStateException("mail server is down"); }

        @Transactional
        public void sameTransaction() { plain(); }

        public void selfInvocation() { sameTransaction(); }

        @Transactional(propagation = Propagation.REQUIRES_NEW)
        public void ownTransaction() { plain(); }
    }

    static class Orders {
        private final JdbcClient db;

        Orders(JdbcClient db) { this.db = db; }

        @Transactional
        public void create(Runnable notification) {
            db.sql("insert into orders values (1)").update();
            try {
                notification.run();
            } catch (Exception e) {
                // "a failed notification must not affect the order"
            }
        }
    }

    public static void main(String[] args) {
        var spring = new SpringApplication(Transactions.class);
        spring.setWebApplicationType(WebApplicationType.NONE);
        try (var app = spring.run()) {
            var db = app.getBean(JdbcClient.class);
            db.sql("create table orders (id int)").update();
            var n = app.getBean(Notifications.class);
            show(app.getBean(Orders.class), db, "without @Transactional", n::plain);
            show(app.getBean(Orders.class), db, "with @Transactional", n::sameTransaction);
            show(app.getBean(Orders.class), db, "with REQUIRES_NEW", n::ownTransaction);
            show(app.getBean(Orders.class), db, "via self-invocation", n::selfInvocation);
        }
    }

    static void show(Orders orders, JdbcClient db, String title, Runnable notification) {
        db.sql("delete from orders").update();
        var result = "no exception";
        try {
            orders.create(notification);
        } catch (Exception e) {
            result = e.getClass().getSimpleName();
        }
        System.out.printf("  notification %-26sorders saved: %d, the caller gets: %s%n", title,
                db.sql("select count(*) from orders").query(Integer.class).single(), result);
    }
}
