package example.events;

import org.springframework.boot.CommandLineRunner;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.core.Ordered;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.annotation.EnableScheduling;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.transaction.support.TransactionTemplate;

@SpringBootApplication
@EnableScheduling
public class Demo implements CommandLineRunner {
    private final JdbcTemplate db;
    private final TransactionTemplate tx;
    private final Shop.Orders orders;
    private final EventLog events;
    private final ApplicationEventPublisher spring;

    Demo(JdbcTemplate db, PlatformTransactionManager tm, Shop.Orders orders, EventLog events, ApplicationEventPublisher spring) {
        this.db = db;
        this.tx = new TransactionTemplate(tm);
        this.orders = orders;
        this.events = events;
        this.spring = spring;
    }

    public static void main(String[] args) {
        SpringApplication.run(Demo.class, args);
        System.exit(0);
    }

    @Override
    public void run(String... args) throws Exception {
        switch (args[0]) {
            case "plain-rollback-inside" -> plainRollback(true);
            case "plain-rollback-after-commit" -> plainRollback(false);
            case "plain-crash" -> tx.executeWithoutResult(s -> {
                dieAfterCommit();
                spring.publishEvent(new PlainWay.PlacedB(orders.insert("mug")));
            });
            case "table-crash" -> tx.executeWithoutResult(s -> {
                dieAfterCommit();
                orders.place("mug");
            });
            case "place" -> {
                for (int i = 0; i < Integer.parseInt(args[1]); i++) {
                    orders.place("mug");
                }
                finishAll();
            }
            case "store-only" -> tx.executeWithoutResult(s -> {     // no wake-up: the rows wait for the workers
                for (int i = 0; i < Integer.parseInt(args[1]); i++) {
                    long order = orders.insert("mug");
                    db.update("INSERT INTO event (type, ref) VALUES ('order-placed', ?)", order);
                    long id = db.queryForObject("SELECT LAST_INSERT_ID()", Long.class);
                    db.update("INSERT INTO event_run (event_id, handler, status, due_at) VALUES "
                            + "(?, 'reserve-stock', 'PENDING', NOW(3)), (?, 'issue-invoice', 'PENDING', NOW(3))", id, id);
                }
            });
            case "work" -> finishAll();                             // run with --events.sweep=true
            case "wait" -> Thread.sleep(2000);
            default -> throw new IllegalArgumentException(args[0]);
        }
    }

    private void finishAll() throws InterruptedException {
        long end = System.currentTimeMillis() + 25_000;
        while (open() > 0 && System.currentTimeMillis() < end) {
            Thread.sleep(100);
        }
    }

    private int open() {
        return db.queryForObject("SELECT COUNT(*) FROM event_run WHERE status IN ('PENDING', 'RUNNING')", Integer.class);
    }

    private void plainRollback(boolean inside) {
        tx.executeWithoutResult(s -> {
            long id = orders.insert("mug");
            spring.publishEvent(inside ? new PlainWay.PlacedA(id) : new PlainWay.PlacedB(id));
            s.setRollbackOnly();
        });
    }

    /** The process dies after the commit and before any AFTER_COMMIT listener. */
    private void dieAfterCommit() {
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override
            public int getOrder() {
                return Ordered.HIGHEST_PRECEDENCE;
            }

            @Override
            public void afterCommit() {
                Runtime.getRuntime().halt(137);
            }
        });
    }
}
