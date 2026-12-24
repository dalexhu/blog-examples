package example.jobs;

import org.quartz.DisallowConcurrentExecution;
import org.quartz.Job;
import org.quartz.JobExecutionContext;
import org.quartz.JobExecutionException;

@DisallowConcurrentExecution
public class ReminderJob implements Job {

    private final Reminders reminders;

    public ReminderJob(Reminders reminders) {
        this.reminders = reminders;
    }

    @Override
    public void execute(JobExecutionContext context) throws JobExecutionException {
        try {
            reminders.run(context.isRecovering() ? "quartz, recovered" : "quartz");
        } catch (InterruptedException e) {
            throw new JobExecutionException(e);
        }
    }
}
