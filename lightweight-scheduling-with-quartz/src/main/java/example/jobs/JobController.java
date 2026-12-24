package example.jobs;

import java.util.Date;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.quartz.CronExpression;
import org.quartz.JobDataMap;
import org.quartz.JobKey;
import org.quartz.Scheduler;
import org.quartz.SchedulerException;
import org.quartz.Trigger;
import org.quartz.TriggerKey;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

@RestController
@RequestMapping("/jobs")
class JobController {

    private final JdbcTemplate db;
    private final Scheduler scheduler;
    private final JobSchedule schedule;
    private final RunHistory history;

    JobController(JdbcTemplate db, Scheduler scheduler, JobSchedule schedule, RunHistory history) {
        this.db = db;
        this.scheduler = scheduler;
        this.schedule = schedule;
        this.history = history;
    }

    /** What the table says, next to what the scheduler will really do. */
    @GetMapping
    List<Map<String, Object>> list() throws SchedulerException {
        List<Map<String, Object>> rows = db.queryForList("SELECT * FROM job ORDER BY name");
        for (Map<String, Object> row : rows) {
            Trigger trigger = scheduler.getTrigger(TriggerKey.triggerKey((String) row.get("name")));
            row.put("next", trigger == null ? null : trigger.getNextFireTime());
        }
        return rows;
    }

    @GetMapping("/{name}/runs")
    List<Map<String, Object>> runs(@PathVariable String name) {
        return history.latest(name);
    }

    /** Checks the expression first, and answers with the next times, so that a person can check the meaning. */
    @PutMapping("/{name}/cron")
    Map<String, Object> cron(@PathVariable String name, @RequestBody String cron) throws Exception {
        if (!CronExpression.isValidExpression(cron)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST);
        }
        Map<String, Object> next = new LinkedHashMap<>();
        Date time = new Date();
        for (int i = 1; i <= 3; i++) {
            time = new CronExpression(cron).getNextValidTimeAfter(time);
            if (time == null && i == 1) {       // valid, but in the past
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST);
            }
            if (time == null) {
                break;
            }
            next.put("next" + i, time);
        }
        change("UPDATE job SET cron = ? WHERE name = ?", cron, name);
        return next;
    }

    @PostMapping("/{name}/pause")
    void pause(@PathVariable String name) {
        change("UPDATE job SET paused = ? WHERE name = ?", true, name);
    }

    @PostMapping("/{name}/resume")
    void resume(@PathVariable String name) {
        change("UPDATE job SET paused = ? WHERE name = ?", false, name);
    }

    @PostMapping("/{name}/run")
    @ResponseStatus(HttpStatus.ACCEPTED)        // started, not finished
    void run(@PathVariable String name) throws SchedulerException {
        if (!scheduler.checkExists(JobKey.jobKey(name))) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND);
        }
        scheduler.triggerJob(JobKey.jobKey(name), new JobDataMap(Map.of("manual", true)));
    }

    /** The table first, then the scheduler. */
    private void change(String sql, Object value, String name) {
        if (db.update(sql, value, name) == 0) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND);
        }
        schedule.sync();
    }
}
