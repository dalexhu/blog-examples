package example.events;

import jakarta.annotation.PreDestroy;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ArrayBlockingQueue;
import java.util.concurrent.ThreadPoolExecutor;
import java.util.concurrent.TimeUnit;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.event.TransactionalEventListener;
import org.springframework.transaction.support.TransactionTemplate;

/** Takes due runs from the table and runs them. Any number of nodes can do this at once. */
@Component
public class Worker {
    record Run(long eventId, String handler, int attempts) {}

    private static final Logger log = LoggerFactory.getLogger(Worker.class);

    private final JdbcTemplate db;
    private final TransactionTemplate tx;
    private final TransactionTemplate claimTx;
    private final Map<String, EventHandler> handlers;
    private final String node;
    private final int maxAttempts;
    private final int leaseSeconds;
    private final boolean sweep;
    private final String lock;

    // A full queue drops the wake-up. That is fine: the row is in the table and the sweep finds it.
    private final ThreadPoolExecutor pool = new ThreadPoolExecutor(2, 2, 0, TimeUnit.SECONDS,
            new ArrayBlockingQueue<>(10), new ThreadPoolExecutor.DiscardPolicy());

    Worker(JdbcTemplate db, PlatformTransactionManager tm, List<EventHandler> handlers,
           @Value("${events.node}") String node, @Value("${events.max-attempts}") int maxAttempts,
           @Value("${events.lease-seconds}") int leaseSeconds, @Value("${events.sweep}") boolean sweep,
           @Value("${demo.no-lock:false}") boolean noLock) {
        this.db = db;
        this.tx = new TransactionTemplate(tm);
        this.claimTx = new TransactionTemplate(tm);
        // Under REPEATABLE READ this query also locks gaps in the index, and publishers would wait for it.
        this.claimTx.setIsolationLevel(TransactionDefinition.ISOLATION_READ_COMMITTED);
        this.handlers = handlers.stream().collect(Collectors.toMap(EventHandler::name, Function.identity()));
        this.node = node;
        this.maxAttempts = maxAttempts;
        this.leaseSeconds = leaseSeconds;
        this.sweep = sweep;
        this.lock = noLock ? "" : " FOR UPDATE SKIP LOCKED";   // the demo also shows what happens without it
    }

    /** The fast way: right after the commit. */
    @TransactionalEventListener
    void stored(EventLog.Stored e) {
        pool.execute(this::drain);
    }

    /** The safe way: whatever is due, whoever left it behind. */
    @Scheduled(fixedDelay = 500)
    void sweep() {
        if (sweep) {
            pool.execute(this::drain);
        }
    }

    /** A normal stop lets the running handlers finish. */
    @PreDestroy
    void stop() throws InterruptedException {
        pool.shutdown();
        pool.awaitTermination(10, TimeUnit.SECONDS);
    }

    void drain() {
        for (Run run = claim(); run != null; run = claim()) {
            execute(run);
        }
    }

    private Run claim() {
        return claimTx.execute(s -> {
            List<Run> due = db.query("""
                    SELECT event_id, handler, attempts FROM event_run
                    WHERE due_at <= NOW(3) ORDER BY due_at LIMIT 1 """ + lock,
                    (rs, i) -> new Run(rs.getLong(1), rs.getString(2), rs.getInt(3)));
            if (due.isEmpty()) {
                return null;
            }
            Run r = due.getFirst();
            db.update("""
                    UPDATE event_run SET status = 'RUNNING', attempts = ?, node = ?,
                           due_at = NOW(3) + INTERVAL ? SECOND
                    WHERE event_id = ? AND handler = ?""",
                    r.attempts + 1, node, leaseSeconds, r.eventId, r.handler);
            return new Run(r.eventId, r.handler, r.attempts + 1);
        });
    }

    private void execute(Run run) {
        EventLog.CURRENT.set(run.eventId);
        try {
            if (run.attempts > maxAttempts) {
                throw new IllegalStateException("claimed " + maxAttempts + " times, never finished");
            }
            EventHandler handler = handlers.get(run.handler);
            if (handler == null) {
                throw new IllegalStateException("no handler with this name");
            }
            tx.executeWithoutResult(s -> {
                String ref = db.queryForObject("SELECT ref FROM event WHERE id = ?", String.class, run.eventId);
                handler.handle(run.eventId, ref);
                // Same transaction as the handler's own writes: both or neither.
                if (finish(run, "DONE", null, null) == 0) {
                    throw new LostClaim();
                }
            });
        } catch (LostClaim e) {
            log.warn("{} lost its claim on {}, rolled back", node, run.handler);
        } catch (Throwable t) {
            boolean last = run.attempts >= maxAttempts;
            tx.execute(s -> last
                    ? finish(run, "DEAD", null, String.valueOf(t.getMessage()))
                    : finish(run, "PENDING", run.attempts, String.valueOf(t.getMessage())));
        } finally {
            EventLog.CURRENT.remove();
        }
    }

    /**
     * Only the attempt that still holds the claim may change the row.
     * Without waitSeconds due_at becomes NULL, and no worker will look at the row again.
     */
    private int finish(Run run, String status, Integer waitSeconds, String error) {
        return db.update("""
                UPDATE event_run SET status = ?, due_at = NOW(3) + INTERVAL ? SECOND, last_error = LEFT(?, 255)
                WHERE event_id = ? AND handler = ? AND status = 'RUNNING' AND attempts = ?""",
                status, waitSeconds, error, run.eventId, run.handler, run.attempts);
    }

    private static class LostClaim extends RuntimeException {}
}
