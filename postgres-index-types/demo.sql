\set QUIET on
SET client_min_messages = warning;
CREATE EXTENSION pg_trgm; CREATE EXTENSION btree_gist;
SELECT setseed(0.5) \g /dev/null
-- 500,000 log lines, written in the order of their time, one per minute
CREATE TABLE logs AS SELECT i AS id, timestamp '2025-01-01' + i * interval '1 minute' AS at, (random() * 100000)::int AS account,
  ARRAY['t' || (random() * 2000)::int, 't' || (random() * 2000)::int] AS tags,
  jsonb_build_object('status', 200 + (random() * 300)::int, 'ip', '192.0.2.' || (random() * 250)::int) AS data,
  md5(i::text) AS message FROM generate_series(1, 500000) i;
VACUUM ANALYZE logs;

-- Run a query; return the index it used and how often it accessed an 8 kB block
-- (found in shared buffers or not; a block that is needed twice counts twice).
CREATE FUNCTION look(q text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE j json; BEGIN
  EXECUTE 'EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) ' || q INTO j;
  RETURN rpad(coalesce(substring(j::text FROM '"Index Name": "([^"]+)"'), 'no index'), 16) ||
    lpad(((j->0->'Plan'->>'Shared Hit Blocks')::int + (j->0->'Plan'->>'Shared Read Blocks')::int)::text, 7) || ' block accesses';
END $$;
CREATE FUNCTION show(label text, q text) RETURNS text LANGUAGE sql AS $$ SELECT rpad(label, 40) || look(q) $$;
-- The size of a table or an index in 8 kB pages.
CREATE FUNCTION size(i text) RETURNS text LANGUAGE sql AS $$ SELECT rpad(i, 40) || lpad(pg_relation_size(i) / 8192 || '', 6) || ' pages in size' $$;
\set day '''SELECT * FROM logs WHERE at >= ''''2025-06-01'''' AND at < ''''2025-06-02'''''''
\set tag '''SELECT * FROM logs WHERE tags @> ARRAY[''''t42'''']'''
\set json '''SELECT * FROM logs WHERE data @> ''''{"status": 404, "ip": "192.0.2.7"}'''''''
\set part '''SELECT * FROM logs WHERE message LIKE ''''%c0ffee%'''''''
\set start '''SELECT * FROM logs WHERE message LIKE ''''c0ffe%'''''''

\echo == without an index
SELECT size('logs');
SELECT show('one day', :day);
\echo == a B-tree on every column
CREATE INDEX at_btree ON logs (at); CREATE INDEX tags_btree ON logs (tags); CREATE INDEX data_btree ON logs (data); CREATE INDEX message_btree ON logs (message text_pattern_ops);
SELECT show('one day', :day); SELECT show('a tag in the array', :tag); SELECT show('two fields in the JSON', :json);
SELECT show('text starts with', :start); SELECT show('text contains', :part);
DROP INDEX tags_btree, data_btree, message_btree;
\echo == GIN
CREATE INDEX tags_gin ON logs USING gin (tags); CREATE INDEX data_gin ON logs USING gin (data); CREATE INDEX message_gin ON logs USING gin (message gin_trgm_ops);
SELECT show('a tag in the array', :tag); SELECT show('two fields in the JSON', :json); SELECT show('text contains', :part);
SELECT show('text contains, two letters', 'SELECT * FROM logs WHERE message LIKE ''%c0%''');
SELECT show('data->>''status'' = ''404''', 'SELECT * FROM logs WHERE data->>''status'' = ''404''');

CREATE INDEX data_gin_path ON logs USING gin (data jsonb_path_ops);
SELECT size('tags_gin'); SELECT size('data_gin'); SELECT size('data_gin_path'); SELECT size('message_gin');
DROP INDEX data_gin_path;

\echo == BRIN
CREATE INDEX at_brin ON logs USING brin (at); CREATE INDEX account_brin ON logs USING brin (account);
SELECT size('at_btree'); SELECT size('at_brin');
DROP INDEX at_btree;
SELECT show('one day', :day);
SET enable_seqscan = off;
SELECT show('one account, values in random order', 'SELECT * FROM logs WHERE account = 777');
RESET enable_seqscan;
UPDATE logs SET message = message WHERE id % 100 = 0;
VACUUM ANALYZE logs;
SELECT show('one day, after updating 1% of the rows', :day);

\echo == what 20,000 new rows cost, in MB of WAL
DROP INDEX tags_gin, data_gin, message_gin, at_brin, account_brin;
CREATE FUNCTION cost(label text, ddl text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE a pg_lsn; r text; BEGIN
  IF ddl <> '' THEN EXECUTE ddl; END IF;
  a := pg_current_wal_insert_lsn();
  INSERT INTO logs SELECT id + 1000000, at + interval '2 years', account, tags, data, md5(id::text || 'x') FROM logs WHERE id <= 20000;
  r := rpad(label, 40) || lpad(round((pg_current_wal_insert_lsn() - a) / 1048576, 1)::text, 6);
  RAISE EXCEPTION USING MESSAGE = r, ERRCODE = 'ZZ999';
EXCEPTION WHEN SQLSTATE 'ZZ999' THEN RETURN SQLERRM; END $$;
SELECT cost('warm-up', '') \g /dev/null
CHECKPOINT; SELECT cost('no index', '');
CHECKPOINT; SELECT cost('B-tree on the time', 'CREATE INDEX x ON logs (at)');
CHECKPOINT; SELECT cost('BRIN on the time', 'CREATE INDEX x ON logs USING brin (at)');
CHECKPOINT; SELECT cost('GIN on the tags', 'CREATE INDEX x ON logs USING gin (tags) WITH (fastupdate = off)');
CHECKPOINT; SELECT cost('GIN on the text', 'CREATE INDEX x ON logs USING gin (message gin_trgm_ops) WITH (fastupdate = off)');

\echo == GiST: bookings of rooms
CREATE TABLE bookings AS SELECT i AS id, (random() * 200)::int AS room, tsrange(s, s + interval '1 hour') AS during
  FROM (SELECT i, timestamp '2025-01-01' + (random() * 500000)::int * interval '1 minute' AS s FROM generate_series(1, 200000) i) x;
VACUUM ANALYZE bookings;
\set now '''SELECT * FROM bookings WHERE during && tsrange(''''2025-06-01 10:00'''', ''''2025-06-01 10:30'''')'''
SELECT show('who overlaps with this half hour', :now);
CREATE INDEX during_btree ON bookings (during); SELECT show('the same, with a B-tree', :now);
CREATE INDEX during_gist ON bookings USING gist (during); SELECT show('the same, with GiST', :now);
CREATE TABLE plan (room int, during tsrange, EXCLUDE USING gist (room WITH =, during WITH &&));
INSERT INTO plan VALUES (1, '[2025-06-01 10:00, 2025-06-01 11:00)'), (2, '[2025-06-01 10:30, 2025-06-01 11:30)'), (1, '[2025-06-01 11:00, 2025-06-01 12:00)');
DO $$ BEGIN INSERT INTO plan VALUES (1, '[2025-06-01 10:30, 2025-06-01 10:45)'); EXCEPTION WHEN exclusion_violation THEN INSERT INTO plan VALUES (0, NULL); END $$;
SELECT rpad('booking room 1 twice at the same time', 40) || CASE WHEN EXISTS (SELECT FROM plan WHERE room = 0) THEN 'refused' ELSE 'accepted' END;
