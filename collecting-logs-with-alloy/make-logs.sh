#!/bin/sh
# Made-up logs. Every "secret" here is fake.
now() { date -u '+%Y-%m-%d %H:%M:%S'; }
cat >> /logs/app.log <<LOG
$(now) INFO [req-0001] GET /orders 200
$(now) INFO [req-0002] GET /healthz 200
$(now) WARN [req-0003] login failed user=demo password=fake-pass-1
$(now) INFO [req-0004] calling API, Authorization: Bearer fake-token-2
$(now) INFO [req-0005] body {"user":"demo","password":"fake-pass-3"}
$(now) ERROR [req-0006] cannot save order
java.lang.IllegalStateException: no connection
	at demo.Orders.save(Orders.java:42)
	at demo.Main.main(Main.java:7)
$(now) INFO [req-0007] GET /healthz 200
$(now) INFO [req-0008] done
2020-01-01 00:00:00 INFO [req-0009] a very old line
LOG
printf '<131>%s localhost diskd[7]: disk 3 has bad sectors\n' "$(date -u '+%b %e %H:%M:%S')" | nc -w 1 alloy 1514
