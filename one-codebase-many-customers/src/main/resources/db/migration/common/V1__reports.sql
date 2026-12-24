-- One structure for every customer. A column only one of them uses stays empty for the others.
CREATE TABLE report (id INT PRIMARY KEY, crew VARCHAR(50), permit_no VARCHAR(50));
CREATE TABLE menu (id INT PRIMARY KEY, title VARCHAR(50), feature VARCHAR(50));
INSERT INTO menu VALUES (1, 'Reports', NULL), (2, 'Weekly summary', 'weekly-summary'), (3, 'Photos', 'photo-page');
