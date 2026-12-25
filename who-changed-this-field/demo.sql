SET client_min_messages = warning;
CREATE TABLE customers (id int PRIMARY KEY, name text, credit numeric, password_hash text, note text);
INSERT INTO customers VALUES (1, 'Ann', 100, 'h1', NULL), (2, 'Bob', 200, 'h2', NULL), (3, 'Cid', 300, 'h3', NULL);

-- One row per changed field. The key is JSON, so any kind of primary key fits.
CREATE TABLE history (id bigserial PRIMARY KEY, at timestamptz DEFAULT now(), source text, table_name text, row_key jsonb, field text, old_value text, new_value text, changed_by text);

-- The way an application usually does it: load, compare, save, write the history.
CREATE FUNCTION app_save(p_user text, p_id int, p_name text, p_credit numeric) RETURNS void LANGUAGE plpgsql AS $$
DECLARE o customers; BEGIN
  SELECT * INTO o FROM customers WHERE id = p_id;
  UPDATE customers SET name = p_name, credit = p_credit WHERE id = p_id;
  IF o.name IS DISTINCT FROM p_name THEN INSERT INTO history (source, table_name, row_key, field, old_value, new_value, changed_by) VALUES ('application', 'customers', jsonb_build_object('id', p_id), 'name', o.name, p_name, p_user); END IF;
  IF o.credit IS DISTINCT FROM p_credit THEN INSERT INTO history (source, table_name, row_key, field, old_value, new_value, changed_by) VALUES ('application', 'customers', jsonb_build_object('id', p_id), 'credit', o.credit, p_credit, p_user); END IF;
END $$;

-- The trigger compares only the fields it is told to. Its arguments: the columns of the key, separated by commas, then the fields.
CREATE FUNCTION write_history() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE o jsonb := to_jsonb(OLD); n jsonb := to_jsonb(NEW); key jsonb; f text; BEGIN
  SELECT jsonb_object_agg(k, n->k) INTO key FROM unnest(string_to_array(TG_ARGV[0], ',')) k;
  FOREACH f IN ARRAY TG_ARGV[1:] LOOP
    IF o->f IS DISTINCT FROM n->f THEN
      INSERT INTO history (source, table_name, row_key, field, old_value, new_value, changed_by)
      VALUES ('trigger', TG_TABLE_NAME, key, f, o->>f, n->>f,
              coalesce(nullif(current_setting('app.user', true), ''), 'database user ' || session_user));
    END IF;
  END LOOP;
  RETURN NEW;
END $$;
CREATE TRIGGER customers_history AFTER UPDATE ON customers FOR EACH ROW EXECUTE FUNCTION write_history('id', 'name', 'credit');
CREATE FUNCTION report(label text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE r text; BEGIN
  SELECT rpad(label, 40) || rpad('application: ' || count(*) FILTER (WHERE source = 'application'), 18) || 'trigger: ' || count(*) FILTER (WHERE source = 'trigger') INTO r FROM history;
  DELETE FROM history; RETURN r; END $$;

\echo == who notices which change? (number of history rows)
SELECT app_save('ann', 1, 'Anna', 100) \g /dev/null
SELECT report('saved in the application');
UPDATE customers SET credit = credit * 2;
SELECT report('UPDATE for all three customers');
SELECT app_save('ann', 1, 'Anna', 200) \g /dev/null
SELECT report('saved without a change');
UPDATE customers SET credit = 200.00 WHERE id = 1;
SELECT report('200 becomes 200.00');
UPDATE customers SET note = NULL, name = NULL WHERE id = 3;
SELECT report('Cid becomes NULL');
UPDATE customers SET password_hash = 'h9' WHERE id = 1;
SELECT report('a field that is not on the list');
BEGIN; SELECT app_save('ann', 1, 'Nobody', 1) \g /dev/null
ROLLBACK;
SELECT report('rolled back');

\echo == who does the trigger think it was?
\set who 'SELECT rpad(:label, 40) || changed_by FROM history WHERE source = ''trigger'' ORDER BY id DESC LIMIT 1;'
UPDATE customers SET credit = credit + 1 WHERE id = 1;
\set label '\'an UPDATE by hand\''
:who
SELECT app_save('ann', 1, 'Ann', 300) \g /dev/null
\set label '\'the application, but it forgot to say\''
:who
BEGIN; SELECT set_config('app.user', 'ann', true) \g /dev/null
UPDATE customers SET credit = credit + 1 WHERE id = 1; COMMIT;
\set label '\'set for the transaction\''
:who
UPDATE customers SET credit = credit + 1 WHERE id = 1;
\set label '\'  the next request, same connection\''
:who
BEGIN; SELECT set_config('app.user', 'ann', false) \g /dev/null
UPDATE customers SET credit = credit + 1 WHERE id = 1; COMMIT;
\set label '\'set for the session\''
:who
UPDATE customers SET credit = credit + 1 WHERE id = 1;
\set label '\'  the next request, same connection\''
:who
SELECT set_config('app.user', '', false) \g /dev/null

\echo == a key made of two columns, joined with a comma
SELECT rpad('A,1 + 2 and A + 1,2', 40) || CASE WHEN concat_ws(',', 'A,1', '2') = concat_ws(',', 'A', '1,2') THEN 'the same key' ELSE 'different' END;
SELECT rpad('the same as JSON', 40) || CASE WHEN jsonb_build_object('code', 'A,1', 'line', '2') = jsonb_build_object('code', 'A', 'line', '1,2') THEN 'the same key' ELSE 'different' END;

CREATE TABLE lines (code text, line text, qty int, PRIMARY KEY (code, line));
INSERT INTO lines VALUES ('A,1', '2', 5);
CREATE TRIGGER lines_history AFTER UPDATE ON lines FOR EACH ROW EXECUTE FUNCTION write_history('code,line', 'qty');
UPDATE lines SET qty = 6;
SELECT rpad('what the trigger stores', 40) || row_key FROM history WHERE table_name = 'lines';

\echo == what was the credit before the last three changes?
DELETE FROM history;
UPDATE customers SET credit = 500 WHERE id = 2; UPDATE customers SET credit = 450 WHERE id = 2; UPDATE customers SET credit = 700 WHERE id = 2;
SELECT field, old_value, new_value FROM history WHERE table_name = 'customers' AND row_key = '{"id": 2}' ORDER BY id;
SELECT 'first old value: ' || (SELECT old_value FROM history WHERE row_key = '{"id": 2}' AND field = 'credit' ORDER BY id LIMIT 1);

\echo == cost: updating 100,000 rows
CREATE TABLE big AS SELECT i AS id, 'n' || i AS name, i::numeric AS credit FROM generate_series(1, 100000) i;
CREATE FUNCTION cost() RETURNS numeric LANGUAGE plpgsql AS $$ DECLARE a pg_lsn := pg_current_wal_insert_lsn(); BEGIN
  UPDATE big SET credit = credit + 1; RETURN round((pg_current_wal_insert_lsn() - a) / 1048576); END $$;
SELECT cost() \g /dev/null
VACUUM big; CHECKPOINT;
SELECT cost() AS plain \gset
CREATE TRIGGER big_history AFTER UPDATE ON big FOR EACH ROW EXECUTE FUNCTION write_history('id', 'name', 'credit');
VACUUM big; CHECKPOINT;
SELECT cost() AS logged \gset
SELECT rpad('WAL without history', 40) || :plain || ' MB';
SELECT rpad('WAL with history', 40) || :logged || ' MB';
