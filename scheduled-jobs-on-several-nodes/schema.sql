-- Every start of the job, whoever started it.
CREATE TABLE runs (
    id       BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    node     TEXT        NOT NULL,
    note     TEXT        NOT NULL,
    started  TIMESTAMPTZ NOT NULL DEFAULT clock_timestamp(),
    finished TIMESTAMPTZ
);

-- Reminders sent without any protection.
CREATE TABLE sent (
    invoice INT  NOT NULL,
    node    TEXT NOT NULL
);

CREATE TABLE invoices (
    id     INT  PRIMARY KEY,
    due_on DATE NOT NULL
);
INSERT INTO invoices SELECT i, DATE '2026-01-31' FROM generate_series(1, 100) i;

-- Reminders sent once: the key says what "the same reminder" means.
CREATE TABLE sent_once (
    invoice INT  NOT NULL,
    due_on  DATE NOT NULL,
    node    TEXT NOT NULL,
    PRIMARY KEY (invoice, due_on)
);

CREATE TABLE shedlock (
    name       VARCHAR(64)  PRIMARY KEY,
    lock_until TIMESTAMP    NOT NULL,
    locked_at  TIMESTAMP    NOT NULL,
    locked_by  VARCHAR(255) NOT NULL
);
