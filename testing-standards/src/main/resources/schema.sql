create table if not exists stock (item varchar(20) primary key, amount int);
create table if not exists orders (id int auto_increment primary key, item varchar(20), note varchar(100));
merge into stock values ('cup', 10);
