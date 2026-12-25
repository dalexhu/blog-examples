SET SESSION cte_max_recursion_depth = 100000;
CREATE TABLE devices (id INT PRIMARY KEY);
INSERT INTO devices WITH RECURSIVE n AS (SELECT 1 i UNION ALL SELECT i + 1 FROM n WHERE i < 50000) SELECT i FROM n;

-- one column per parameter
CREATE TABLE devices_wide (
  id INT PRIMARY KEY, temperature DECIMAL(10,2), pressure DECIMAL(10,2), status VARCHAR(20),
  p4 VARCHAR(50), p5 VARCHAR(50), p6 VARCHAR(50), p7 VARCHAR(50), p8 VARCHAR(50), p9 VARCHAR(50), p10 VARCHAR(50),
  KEY (status, temperature));
INSERT INTO devices_wide SELECT id, (id * 7919 % 10000) / 100, 100 + id % 50, IF(id * 31 % 100 = 0, 'fault', 'ok'), 'value 4', 'value 5', 'value 6', 'value 7', 'value 8', 'value 9', 'value 10' FROM devices;

-- one row per parameter
CREATE TABLE params (device_id INT, code VARCHAR(30), value VARCHAR(50), PRIMARY KEY (device_id, code), KEY (code, value));
INSERT INTO params
  SELECT id, 'TEMPERATURE', temperature FROM devices_wide UNION ALL SELECT id, 'PRESSURE', pressure FROM devices_wide UNION ALL SELECT id, 'STATUS', status FROM devices_wide
  UNION ALL SELECT id, 'P4', p4 FROM devices_wide UNION ALL SELECT id, 'P5', p5 FROM devices_wide UNION ALL SELECT id, 'P6', p6 FROM devices_wide UNION ALL SELECT id, 'P7', p7 FROM devices_wide
  UNION ALL SELECT id, 'P8', p8 FROM devices_wide UNION ALL SELECT id, 'P9', p9 FROM devices_wide UNION ALL SELECT id, 'P10', p10 FROM devices_wide;

-- everything in one JSON column, two parameters with an index
CREATE TABLE devices_json (
  id INT PRIMARY KEY, params JSON,
  status VARCHAR(20) AS (params->>'$.STATUS'), temperature DECIMAL(10,2) AS (params->>'$.TEMPERATURE'),
  KEY (status, temperature));
INSERT INTO devices_json (id, params) SELECT id, JSON_OBJECT('TEMPERATURE', temperature, 'PRESSURE', pressure, 'STATUS', status, 'P4', p4, 'P5', p5, 'P6', p6, 'P7', p7, 'P8', p8, 'P9', p9, 'P10', p10) FROM devices_wide;
ANALYZE TABLE devices, devices_wide, params, devices_json;
