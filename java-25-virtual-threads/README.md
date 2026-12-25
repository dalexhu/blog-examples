# Virtual threads on Java 21 and 25

The same program runs on both versions: tasks that wait, tasks that compute, tasks that
wait inside `synchronized`, a service with room for ten callers, and a `ThreadLocal`.
On Java 25 it also shows structured concurrency, scoped values, compact object headers
and the AOT cache.

## Requirements

Docker.

## Run

    ./run.sh

## Expected output

The times vary a little. The line to compare is "wait inside synchronized".

    Java 21, 2 processors
    wait: 2000 x 100 ms, pool of 200                       1054 ms
    wait: 2000 x 100 ms, virtual threads                    115 ms
    compute: 16 tasks, pool of 2                            877 ms
    compute: 16 tasks, virtual threads                      867 ms
    wait inside synchronized: 100 x 100 ms                 5100 ms
    500 calls, room for 10                                  490 refused
    500 calls, room for 10, with a semaphore                  0 refused
    2000 tasks with a ThreadLocal, pool of 20                20 buffers
    2000 tasks with a ThreadLocal, virtual threads         2000 buffers

    Java 25, 2 processors
    wait: 2000 x 100 ms, pool of 200                       1058 ms
    wait: 2000 x 100 ms, virtual threads                    121 ms
    compute: 16 tasks, pool of 2                            854 ms
    compute: 16 tasks, virtual threads                      860 ms
    wait inside synchronized: 100 x 100 ms                  101 ms
    500 calls, room for 10                                  490 refused
    500 calls, room for 10, with a semaphore                  0 refused
    2000 tasks with a ThreadLocal, pool of 20                20 buffers
    2000 tasks with a ThreadLocal, virtual threads         2000 buffers

    both succeed
      price finished for Ann
      stock finished for Ann
      -> price + stock, after about 0.3 s
    one fails: executor and Future
      price finished for Ann
      -> ExecutionException: java.lang.IllegalStateException: no stock, after about 1.0 s
    one fails: structured
      price was cancelled
      -> FailedException: java.lang.IllegalStateException: no stock, after about 0.1 s
    first answer wins
      mirror 2 finished for Ann
      mirror 1 was cancelled
      -> mirror 2, after about 0.2 s
    outside the scope, is USER set? false

    object headers, default:  64 MB for two million small objects
    object headers, compact:  48 MB for two million small objects
    start, ten runs on average:       454 ms
    the same with an AOT cache:       415 ms

## Clean up

The containers remove themselves. The images `eclipse-temurin:21-jdk` and
`eclipse-temurin:25-jdk` stay.
