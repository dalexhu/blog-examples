package example.jobs;

/** One row of the job table. */
record JobRow(String name, String handler, String cron, boolean paused, boolean catchUp) {
}
