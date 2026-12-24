package example.jobs;

import java.time.Duration;
import javax.sql.DataSource;
import net.javacrumbs.shedlock.core.LockProvider;
import net.javacrumbs.shedlock.provider.jdbctemplate.JdbcTemplateLockProvider;
import net.javacrumbs.shedlock.spring.annotation.EnableSchedulerLock;
import net.javacrumbs.shedlock.spring.annotation.SchedulerLock;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Profile;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/** Every node still wakes up; the one that gets the row in the database does the work. */
@Configuration
@Profile("lock")
@EnableSchedulerLock(defaultLockAtMostFor = "60s")
class LockedSchedule {

    @Bean
    LockProvider lockProvider(DataSource dataSource) {
        return new JdbcTemplateLockProvider(JdbcTemplateLockProvider.Configuration.builder()
                .withJdbcTemplate(new JdbcTemplate(dataSource))
                .usingDbTime()
                .build());
    }

    @Component
    @Profile("lock")
    static class Timer {

        private final LockedJob job;
        private final Duration late;

        Timer(LockedJob job, @Value("${job.late}") Duration late) {
            this.job = job;
            this.late = late;
        }

        @Scheduled(cron = "${job.cron}")
        void fire() throws InterruptedException {
            Thread.sleep(late);     // stands in for a clock that is behind, or a long pause
            job.run();
        }
    }

    @Component
    @Profile("lock")
    static class LockedJob {

        private final Reminders reminders;

        LockedJob(Reminders reminders) {
            this.reminders = reminders;
        }

        @SchedulerLock(name = "reminders", lockAtMostFor = "${job.at-most}", lockAtLeastFor = "${job.at-least}")
        public void run() throws InterruptedException {
            reminders.run("lock");
        }
    }
}
