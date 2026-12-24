package example.events;

import java.sql.Statement;
import java.util.List;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.support.GeneratedKeyHolder;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/** Writes an event, and one run per handler, in the caller's transaction. */
@Component
public class EventLog {
    /** Only a wake-up call. Losing it costs time, not the event. */
    public record Stored(long eventId) {}

    static final ThreadLocal<Long> CURRENT = new ThreadLocal<>();

    private final JdbcTemplate db;
    private final List<EventHandler> handlers;
    private final ApplicationEventPublisher publisher;

    EventLog(JdbcTemplate db, List<EventHandler> handlers, ApplicationEventPublisher publisher) {
        this.db = db;
        this.handlers = handlers;
        this.publisher = publisher;
    }

    @Transactional(propagation = Propagation.MANDATORY)   // no transaction, no event
    public long publish(String type, String ref) {
        var key = new GeneratedKeyHolder();
        db.update(c -> {
            var s = c.prepareStatement("INSERT INTO event (type, ref, parent_id) VALUES (?, ?, ?)",
                    Statement.RETURN_GENERATED_KEYS);
            s.setString(1, type);
            s.setString(2, ref);
            s.setObject(3, CURRENT.get());
            return s;
        }, key);
        long id = key.getKey().longValue();
        for (EventHandler h : handlers) {
            if (h.eventType().equals(type)) {
                db.update("INSERT INTO event_run (event_id, handler, status, due_at) VALUES (?, ?, 'PENDING', NOW(3))",
                        id, h.name());
            }
        }
        publisher.publishEvent(new Stored(id));
        return id;
    }
}
