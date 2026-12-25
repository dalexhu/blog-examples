package example.jobs;

import java.net.InetAddress;
import java.time.Duration;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;

/** The work itself: one reminder per open invoice. It knows nothing about schedules or locks. */
@Component
public class Reminders {

    private final JdbcTemplate db;
    private final int steps;
    private final Duration stepTime;
    private final String node = InetAddress.getLocalHost().getHostName();

    Reminders(JdbcTemplate db, @Value("${job.steps}") int steps, @Value("${job.step-time}") Duration stepTime)
            throws Exception {
        this.db = db;
        this.steps = steps;
        this.stepTime = stepTime;
    }

    public void run(String note) throws InterruptedException {
        Long id = db.queryForObject("INSERT INTO runs (node, note) VALUES (?, ?) RETURNING id", Long.class, node, note);
        for (int invoice = 1; invoice <= steps; invoice++) {
            Thread.sleep(stepTime);
            db.update("INSERT INTO sent (invoice, node) VALUES (?, ?)", invoice, node);
            // The date comes from the invoice. With current_date, a rerun after midnight would have a new key.
            db.update("INSERT INTO sent_once (invoice, due_on, node) SELECT id, due_on, ? FROM invoices WHERE id = ? ON CONFLICT DO NOTHING",
                    node, invoice);
        }
        db.update("UPDATE runs SET finished = clock_timestamp() WHERE id = ?", id);
    }
}
