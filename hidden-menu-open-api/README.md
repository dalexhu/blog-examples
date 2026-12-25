# The menu is hidden, but the API is open

Starts the same Spring Boot application with different rules and calls its endpoints as
a user who may only read orders. A test then looks for endpoints without a rule.

## Requirements

Docker, and access to Maven Central. The first run downloads the libraries.

## Run

    ./run.sh

## Expected output

    building (the first run downloads the libraries)
    ann's menu: ["Orders"]
    == ann may only read orders. What does the API answer her?
                                            menu hidden   rules, else open  rules, else closed
    GET /api/users                          200           403               403
    DELETE /api/users/2                     200           403               403
    POST /api/users/2/reset-password        200           200               403
    GET /api/reports/users.csv              200           200               403
    == the administrator, with everything closed by default
    GET /api/users                          200
    DELETE /api/users/2                     200
    POST /api/users/2/reset-password        403
    GET /api/reports/users.csv              403
    == ann may read orders. Order 2 belongs to bob
    GET /api/orders/1                       200 {"id":1,"owner":"ann"}
    GET /api/orders/2                       200 {"id":2,"owner":"bob"}
    GET /api/my-orders/1                    200 {"id":1,"owner":"ann"}
    GET /api/my-orders/2                    404
    == the same order, when the error page is closed as well
    GET /api/my-orders/2                    403
    == a test that calls every endpoint as somebody without the permission
    rules, else open                        3 of 8 open by mistake
      GET /api/reports/users.csv
      POST /api/users/{id}/reset-password
      any method /api/old-export
    rules, else closed                      0 of 8 open by mistake
    closed: nothing open by mistake, 401 without a login, and what is allowed works

## Clean up

The container is removed when the script ends. The image `maven:3.9-eclipse-temurin-21` stays.
