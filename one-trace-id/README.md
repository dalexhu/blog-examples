# One trace ID from nginx to the user

nginx creates an ID for each request, a small Spring Boot application puts it into its
log lines, and the user gets it with the error. The script also shows when the ID gets
lost on other threads.

## Requirements

Docker, and access to Maven Central. The first run downloads the libraries.

## Run

    ./run.sh

## Expected output

    building (the first run downloads the libraries)
    == one failing request, seen from three places
    the user:   {"message":"Something went wrong","traceId":"<id>"}
    nginx:      <id> GET /orders/7 500
    the server: [<id>] loading order 7
    the server: [<id>] asking the stock service
    the server: [<id>] order 7 could not be loaded
    == the rest happens inside the application
    -- which id does the other thread have?
    thread pool                               none
    thread pool, id carried over              the id of the request
    CompletableFuture.supplyAsync             none
    a new virtual thread                      none
    parallel stream                           some of the work has it, some doesn't
    -- somebody sets the id in a pool and doesn't remove it
    the next task                             the id of ANOTHER request
    -- the pool is full, so the task runs on the thread that handed it over
    afterwards, MDC.clear()                   none
    afterwards, previous values restored      the id of the request
    -- a saved event is retried later, by a scheduled job
    id of the job                             a different id
    id stored with the event                  the id of the request
    == the client sends its own id straight to the application
    mobile-2f9c1e0a           mobile-2f9c1e0a
    1] payment accepted [x    a new id

## Clean up

The containers and the network are removed when the script ends. The images
`maven:3.9-eclipse-temurin-21` and `nginx:1.30-alpine` stay.
