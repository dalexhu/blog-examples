package example.jobs;

/** The work of a job. An ordinary Spring bean that knows nothing about Quartz. */
public interface JobHandler {

    /** @return one line about what was done, for the history */
    String run() throws Exception;
}
