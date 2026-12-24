# Trying a SQL review workflow with Archery

Starts [Archery](https://github.com/hhyo/Archery) with a made-up `shop` database and takes two people, `dev` and
`dba`, through it over HTTP:

1. what the checker refuses (`DROP TABLE`, `DELETE` without `WHERE`, a column without a comment)
2. a change: submit, approve, run, and who is not allowed to do what
3. the generated rollback, run as a ticket of its own
4. a statement that fails in the middle of a ticket: the ones before it stay done
5. the rollback of a dropped column brings back the column, not its values
6. the rollback of a delete misses the rows a foreign key deleted
7. queries: access, row limit, masking, two ways around the masking, history
8. an approved export: neither masked nor held to the query row limit
9. what the database itself sees: one account, and never a person

## Requirements

Docker with Compose v2, about 2 GB of free memory and port 9123 free on the loopback address. The images are `linux/amd64`
(`hhyo/archery:v1.14.0`, `hanchuanchuan/goinception:v1.3.0`, `mysql:5.7.44`), about 3 GB together; on an ARM Mac they
run under emulation. All passwords are fake. This is a demo, not a deployment.

## Run

```sh
./run.sh        # start, run the demo, remove everything (about a minute once the images are there)
./run.sh keep   # leave it running at http://127.0.0.1:9123/ (dev / fake-dev, dba / fake-dba)
```

## Expected output

Archery's own messages are in Chinese. The lines worth looking for:

```
DELETE FROM customer    -> workflow_autoreviewwrong ['Please set the where condition.']
dev runs it unapproved: 400 ...
same rows as before: True
status: workflow_exception
rows now: [[1, 'Ann', 7], [2, 'Ben', 1], ... [4, 'Dan', 2], ...]
customer 6: [[6, 'Fay']] | its two notes: []
dev asks for 100 rows, granted 3: [[1, '555***0001'], [2, '555***0002'], [3, '555***0003']]
select left(phone, 6) a, right(phone, 4) b from customer where id = 1  -> [['555000', '0001']]
"1","5550000001"
```

## Clean up

`./run.sh` cleans up after itself. After `./run.sh keep`:

```sh
docker compose down -v
```
