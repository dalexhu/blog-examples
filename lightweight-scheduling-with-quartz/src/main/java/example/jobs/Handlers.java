package example.jobs;

import java.time.Duration;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.jdbc.core.JdbcTemplate;

/** Three made-up jobs. In a real application each would be a class in its own domain. */
@Configuration
class Handlers {

    @Bean
    JobHandler dailyReport(@Value("${report-time}") Duration time) {
        return () -> {
            Thread.sleep(time);
            return "orders=42";
        };
    }

    @Bean
    JobHandler brokenImport() {
        return () -> {
            throw new IllegalStateException("file not found: prices.csv");
        };
    }

    @Bean
    JobHandler purgeRuns(JdbcTemplate db, @Value("${run-history-days}") int days) {
        return () -> "removed=" + db.update(
                "DELETE FROM job_run WHERE started < now() - make_interval(days => ?)", days);
    }
}
