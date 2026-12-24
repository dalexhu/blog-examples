package example.jobs;

import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import org.quartz.CronScheduleBuilder;
import org.quartz.JobBuilder;
import org.quartz.JobDetail;
import org.quartz.JobKey;
import org.quartz.Scheduler;
import org.quartz.SchedulerException;
import org.quartz.TriggerBuilder;
import org.quartz.TriggerKey;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.jdbc.core.DataClassRowMapper;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/** Makes the scheduler in memory follow the job table: at startup, after a change, and every few seconds. */
@Component
class JobSchedule {

    private static final Logger log = LoggerFactory.getLogger(JobSchedule.class);

    private final Scheduler scheduler;
    private final JdbcTemplate db;
    private final Set<String> handlers;
    private final Map<String, JobRow> applied = new HashMap<>();

    JobSchedule(Scheduler scheduler, JdbcTemplate db, Map<String, JobHandler> handlers) {
        this.scheduler = scheduler;
        this.db = db;
        this.handlers = handlers.keySet();
    }

    @Scheduled(fixedDelay = 5000)
    synchronized void sync() {
        List<JobRow> rows = db.query("SELECT * FROM job", new DataClassRowMapper<>(JobRow.class));
        Set<String> gone = new HashSet<>(applied.keySet());
        for (JobRow row : rows) {
            gone.remove(row.name());
            if (!row.equals(applied.get(row.name()))) {
                try {
                    apply(row);
                } catch (Exception e) {     // one bad row must not stop the others
                    log.error("Job {} is NOT scheduled: {}", row.name(), e.getMessage());
                }
                applied.put(row.name(), row);
            }
        }
        for (String name : gone) {
            try {
                scheduler.deleteJob(JobKey.jobKey(name));
                applied.remove(name);
            } catch (SchedulerException e) {
                log.error("Job {} could not be removed: {}", name, e.getMessage());
            }
        }
    }

    private void apply(JobRow row) throws SchedulerException {
        TriggerKey trigger = TriggerKey.triggerKey(row.name());
        scheduler.unscheduleJob(trigger);
        if (!handlers.contains(row.handler())) {
            throw new IllegalArgumentException("no handler named " + row.handler());
        }
        JobDetail job = JobBuilder.newJob(JobRunner.class)
                .withIdentity(row.name())
                .usingJobData("handler", row.handler())
                .storeDurably()                     // stays known without a trigger, for a run by hand
                .build();
        scheduler.addJob(job, true);
        if (!row.paused()) {                        // paused simply means: no trigger
            CronScheduleBuilder cron = CronScheduleBuilder.cronSchedule(row.cron());
            scheduler.scheduleJob(TriggerBuilder.newTrigger()
                    .withIdentity(trigger)
                    .forJob(job)
                    .withSchedule(row.catchUp()
                            ? cron.withMisfireHandlingInstructionFireAndProceed()
                            : cron.withMisfireHandlingInstructionDoNothing())
                    .build());
        }
        log.info("Job {}: {}", row.name(), row.paused() ? "paused" : row.cron());
    }
}
