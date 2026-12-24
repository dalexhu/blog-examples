CREATE TABLE event (
  id         BIGINT AUTO_INCREMENT PRIMARY KEY,
  type       VARCHAR(50) NOT NULL,
  ref        VARCHAR(50) NOT NULL,              -- the id of the order; handlers read the rest
  parent_id  BIGINT NULL,                       -- the event whose handler published this one
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  KEY (created_at)
);

CREATE TABLE event_run (                        -- one row per event and handler
  event_id   BIGINT NOT NULL,
  handler    VARCHAR(50) NOT NULL,
  status     VARCHAR(10) NOT NULL,              -- PENDING, RUNNING, DONE, DEAD
  attempts   INT NOT NULL DEFAULT 0,
  due_at     DATETIME(3) NULL,                  -- PENDING: run after this. RUNNING: the claim ends here.
                                                -- DONE, DEAD: NULL, nothing left to do
  node       VARCHAR(50) NULL,
  last_error VARCHAR(255) NULL,
  PRIMARY KEY (event_id, handler),
  KEY due (due_at),
  FOREIGN KEY (event_id) REFERENCES event (id) ON DELETE CASCADE
);

-- The shop
CREATE TABLE orders  (id BIGINT AUTO_INCREMENT PRIMARY KEY, item VARCHAR(20) NOT NULL);
CREATE TABLE stock   (item VARCHAR(20) PRIMARY KEY, quantity INT NOT NULL);
CREATE TABLE invoice (id BIGINT AUTO_INCREMENT PRIMARY KEY, order_id BIGINT NOT NULL UNIQUE);
INSERT INTO stock VALUES ('mug', 1000);

-- For the demo only: things that a rollback cannot take back
CREATE TABLE mail    (id BIGINT AUTO_INCREMENT PRIMARY KEY, order_id BIGINT NOT NULL);
CREATE TABLE started (event_id BIGINT, handler VARCHAR(50), node VARCHAR(50));
