-- What should run, and when. This table is the only place that decides it.
CREATE TABLE job (
    name     VARCHAR(100) PRIMARY KEY,
    handler  VARCHAR(100) NOT NULL,                 -- name of a Spring bean, never a class name
    cron     VARCHAR(100) NOT NULL,
    paused   BOOLEAN      NOT NULL DEFAULT FALSE,
    catch_up BOOLEAN      NOT NULL DEFAULT FALSE    -- after a missed time: run once now, or wait for the next
);

-- What did run.
CREATE TABLE job_run (
    id       BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    job      VARCHAR(100)  NOT NULL,
    manual   BOOLEAN       NOT NULL,
    node     VARCHAR(255)  NOT NULL,
    started  TIMESTAMPTZ   NOT NULL DEFAULT clock_timestamp(),
    finished TIMESTAMPTZ,
    status   VARCHAR(20)   NOT NULL DEFAULT 'RUNNING',   -- SUCCESS, FAILED, INTERRUPTED
    message  VARCHAR(500)
);
CREATE INDEX job_run_job_started ON job_run (job, started DESC);
CREATE INDEX job_run_started ON job_run (started);

INSERT INTO job (name, handler, cron) VALUES
    ('daily-report', 'dailyReport', '0 0 6 * * ?'),
    ('broken-import', 'brokenImport', '0 0 7 * * ?'),
    ('purge-runs', 'purgeRuns', '0 30 3 * * ?'),
    ('typo', 'dailyReprot', '0 0 8 * * ?');
