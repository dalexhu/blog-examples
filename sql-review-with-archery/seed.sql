CREATE DATABASE shop DEFAULT CHARACTER SET utf8mb4;
CREATE DATABASE other DEFAULT CHARACTER SET utf8mb4;
CREATE TABLE other.secret (id INT PRIMARY KEY);

USE shop;
CREATE TABLE customer (
  id     INT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT 'id',
  name   VARCHAR(50)  NOT NULL DEFAULT '' COMMENT 'name',
  phone  VARCHAR(20)  NOT NULL DEFAULT '' COMMENT 'phone',
  level  INT          NOT NULL DEFAULT 0 COMMENT 'level',
  PRIMARY KEY (id)
) COMMENT 'customers, all made up';
INSERT INTO customer (name, phone, level) VALUES
  ('Ann', '5550000001', 1), ('Ben', '5550000002', 1), ('Cat', '5550000003', 2),
  ('Dan', '5550000004', 2), ('Eve', '5550000005', 3), ('Fay', '5550000006', 3);

CREATE TABLE customer_note (
  id          INT UNSIGNED NOT NULL COMMENT 'id',
  customer_id INT UNSIGNED NOT NULL COMMENT 'customer',
  PRIMARY KEY (id),
  FOREIGN KEY (customer_id) REFERENCES customer (id) ON DELETE CASCADE
) COMMENT 'goes away with its customer';
INSERT INTO customer_note VALUES (1, 6), (2, 6), (3, 1);

-- The account Archery uses for this one instance: one schema, no DROP, no SUPER.
-- The two REPLICATION privileges are global, and are what reading the binlog takes.
CREATE USER 'archery_shop'@'%' IDENTIFIED BY 'fake-shop';
GRANT SELECT, INSERT, UPDATE, DELETE, CREATE, ALTER, INDEX ON shop.* TO 'archery_shop'@'%';
GRANT REPLICATION CLIENT, REPLICATION SLAVE ON *.* TO 'archery_shop'@'%';

-- Where goInception stores rollback statements. It creates one schema per target schema.
CREATE USER 'goinception_backup'@'%' IDENTIFIED BY 'fake-backup';
GRANT SELECT, INSERT, UPDATE, DELETE, CREATE, ALTER, INDEX ON *.* TO 'goinception_backup'@'%';
