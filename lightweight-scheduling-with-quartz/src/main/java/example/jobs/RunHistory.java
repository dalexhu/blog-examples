package example.jobs;

import java.net.InetAddress;
import java.net.UnknownHostException;
import java.util.List;
import java.util.Map;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;

@Component
class RunHistory {

    private final JdbcTemplate db;
    private final String node = InetAddress.getLocalHost().getHostName();

    RunHistory(JdbcTemplate db) throws UnknownHostException {
        this.db = db;
        // This node has just started, so whatever it left RUNNING did not finish.
        db.update("UPDATE job_run SET status = 'INTERRUPTED' WHERE status = 'RUNNING' AND node = ?", node);
    }

    /** Written before the work, so that a run cut short leaves a trace. */
    long started(String job, boolean manual) {
        return db.queryForObject("INSERT INTO job_run (job, manual, node) VALUES (?, ?, ?) RETURNING id",
                Long.class, job, manual, node);
    }

    void finished(long run, String status, String message) {
        String text = message != null && message.length() > 500 ? message.substring(0, 500) : message;
        db.update("UPDATE job_run SET finished = clock_timestamp(), status = ?, message = ? WHERE id = ?",
                status, text, run);
    }

    List<Map<String, Object>> latest(String job) {
        return db.queryForList("SELECT * FROM job_run WHERE job = ? ORDER BY started DESC LIMIT 20", job);
    }
}
