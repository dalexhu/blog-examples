package example.jobs;

import org.quartz.CronScheduleBuilder;
import org.quartz.JobBuilder;
import org.quartz.JobDetail;
import org.quartz.Trigger;
import org.quartz.TriggerBuilder;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Profile;

/** The schedule itself lives in the database. The first node writes it, the others find it there. */
@Configuration
@Profile("quartz")
class QuartzSchedule {

    @Bean
    JobDetail reminderJob() throws ClassNotFoundException {
        return JobBuilder.newJob(ReminderJob.class)
                .withIdentity("reminders")
                .requestRecovery()          // run it again if the node running it dies
                .storeDurably()
                .build();
    }

    @Bean
    Trigger reminderTrigger(JobDetail reminderJob, @Value("${job.cron}") String cron) {
        return TriggerBuilder.newTrigger()
                .withIdentity("reminders")
                .forJob(reminderJob)
                .withSchedule(CronScheduleBuilder.cronSchedule(cron).withMisfireHandlingInstructionFireAndProceed())
                .build();
    }
}
