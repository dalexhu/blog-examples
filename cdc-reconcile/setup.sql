-- src is the old database, dst what the CDC wrote. 20000 orders, copied correctly.
SET SESSION cte_max_recursion_depth = 20000;
CREATE DATABASE src; CREATE DATABASE dst;
CREATE TABLE src.orders (
  id INT PRIMARY KEY, customer VARCHAR(40), note VARCHAR(40), weight DOUBLE, paid_at TIMESTAMP NULL
) CHARACTER SET latin1;
INSERT INTO src.orders
WITH RECURSIVE n AS (SELECT 1 AS i UNION ALL SELECT i + 1 FROM n WHERE i < 20000)
SELECT i, CONCAT('café ', i), IF(i % 7 = 0, NULL, 'ok'), i / 3, '2026-06-01 12:00:00' + INTERVAL i MINUTE FROM n;
CREATE TABLE dst.orders (
  id INT PRIMARY KEY, customer VARCHAR(40), note VARCHAR(40), weight DOUBLE, paid_at TIMESTAMP NULL
) CHARACTER SET utf8mb4;
INSERT INTO dst.orders SELECT * FROM src.orders;
