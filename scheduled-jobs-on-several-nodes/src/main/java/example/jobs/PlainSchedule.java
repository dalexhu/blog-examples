package example.jobs;

import org.springframework.context.annotation.Profile;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/** Nothing is shared between the nodes. */
@Component
@Profile("plain")
class PlainSchedule {

    private final Reminders reminders;

    PlainSchedule(Reminders reminders) {
        this.reminders = reminders;
    }

    @Scheduled(cron = "${job.cron}")
    void fire() throws InterruptedException {
        reminders.run("plain");
    }
}
