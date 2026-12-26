# Rules from a backend coding standard, tried out

Small Spring Boot programs that follow rules many coding standards contain, and show
what really happens.

- [Errors](src/main/java/demo/Errors.java): two global exception handlers and the HTTP status
- [Transactions](src/main/java/demo/Transactions.java): catching an exception inside a transaction
- [Logs](src/main/java/demo/Logs.java): what a log entry tells you, and a line break in a name
- [Settings](src/main/java/demo/Settings.java): an `application.yml` in a module, typing mistakes, missing values

[demo.sh](demo.sh) runs them inside the container and stops if a result is not the expected one.

## Requirements

Docker. The first run downloads Maven's image and the Spring Boot libraries.

## Run

    ./run.sh

## Expected output

    == six mistakes, two global exception handlers
      handler: as-written
        the item does not exist   200  {"code":"NOT_FOUND","message":"Item 7 does not exist"}
        a bug in our code         200  {"code":"UNKNOWN","message":"Unknown error"}
        no such address           200  {"code":"UNKNOWN","message":"Unknown error"}
        DELETE is not supported   200  {"code":"UNKNOWN","message":"Unknown error"}
        id=abc                    200  {"code":"UNKNOWN","message":"Unknown error"}
        the JSON is broken        200  {"code":"UNKNOWN","message":"Unknown error"}
        failed requests according to the metrics: 0 of 6
      handler: with-status
        the item does not exist   404  {"code":"NOT_FOUND","message":"Item 7 does not exist"}
        a bug in our code         500  {"code":"UNKNOWN","message":"Unknown error"}
        no such address           404  {"code":"REQUEST","message":"Not Found"}
        DELETE is not supported   405  {"code":"REQUEST","message":"Method Not Allowed"}
        id=abc                    400  {"code":"REQUEST","message":"Bad Request"}
        the JSON is broken        400  {"code":"REQUEST","message":"Bad Request"}
        failed requests according to the metrics: 6 of 6
    == the notification fails and the exception is caught
      notification without @Transactional    orders saved: 1, the caller gets: no exception
      notification with @Transactional       orders saved: 0, the caller gets: UnexpectedRollbackException
      notification with REQUIRES_NEW         orders saved: 1, the caller gets: no exception
      notification via self-invocation       orders saved: 1, the caller gets: no exception
    == the same failure, a TimeoutException, in the log
      log.error("... error={}", id, e.getMessage())     1 entries, names the exception: no, line number: no
      log.error("...", id, e)                           1 entries, names the exception: yes, line number: yes
      the same, logged again by the caller              2 entries, names the exception: yes, line number: yes
    == a user calls himself "ann<line break>... Login succeeded: name=admin"
      plain text                                        2 lines, the second: Login succeeded: name=admin
      JSON (logging.structured.format.console=ecs)      1 line
    == the application sets mail.host, the module has host, port and from
      both have an application.yml                      host=smtp.example.com, port=null, from=null
      the application imports mail-defaults.yml         host=localhost, port=587, from=noreply@example.com
      the default port is in the Java class             host=smtp.example.com, port=587, from=a@example.com
    == a typing mistake and a missing value
      mail.prot=25                                      host=smtp.example.com, port=null, from=null
      mail.prot=25, unknown names are refused           does not start: mail.prot The elements [mail.prot] were left unbound.
      no mail.from, with @NotBlank                      does not start: mail.from must not be blank

## Clean up

The container and its image are removed when the script ends. The Maven image stays,
and so does Docker's build cache.
