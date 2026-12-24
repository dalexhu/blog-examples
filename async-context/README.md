# Which user does a background task see?

Two requests share one pool thread. Compares `ThreadLocal`,
`InheritableThreadLocal`, a `TaskDecorator` and two ready-made solutions, and
shows where a decorator does not reach.

## Requirements

Docker, and access to Maven Central.

## Run

    ./run.sh

## Expected output

    building (the first run downloads the libraries)
    ThreadLocal                        ann's task sees null  bob's task sees null
    InheritableThreadLocal             ann's task sees ann   bob's task sees ann
    TaskDecorator that copies          ann's task sees ann   bob's task sees bob
    ContextPropagatingTaskDecorator    ann's task sees ann   bob's task sees bob
    TransmittableThreadLocal           ann's task sees ann   bob's task sees bob
    == a task without a user, right after ann's task
       decorator without cleaning up         ann
       decorator that cleans up              null
    == the pool is full and the request thread runs the task itself (CallerRunsPolicy)
       decorator that always removes         request continues as null
       decorator that restores               request continues as ann
    == places a TaskDecorator does not reach
       CompletableFuture.supplyAsync(...)    null
       parallelStream()                      some elements saw null
       new virtual thread                    null
    == the context is one shared, changeable object
       background task sees                  ""

## Clean up

The container is removed when the script ends. The image
`maven:3.9-eclipse-temurin-21` stays.
