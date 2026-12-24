package example.jobs;

import java.util.Map;
import org.quartz.DisallowConcurrentExecution;
import org.quartz.Job;
import org.quartz.JobExecutionContext;

/** The only Quartz job class. It finds the bean that does the work, and writes the history. */
@DisallowConcurrentExecution
public class JobRunner implements Job {

    private final Map<String, JobHandler> handlers;
    private final RunHistory history;

    public JobRunner(Map<String, JobHandler> handlers, RunHistory history) {
        this.handlers = handlers;
        this.history = history;
    }

    @Override
    public void execute(JobExecutionContext context) {
        var data = context.getMergedJobDataMap();
        long run = history.started(context.getJobDetail().getKey().getName(), data.getBooleanValue("manual"));
        try {
            history.finished(run, "SUCCESS", handlers.get(data.getString("handler")).run());
        } catch (Throwable e) {     // an Error must not leave the run open either
            history.finished(run, "FAILED", e.getClass().getSimpleName() + ": " + e.getMessage());
        }
    }
}
