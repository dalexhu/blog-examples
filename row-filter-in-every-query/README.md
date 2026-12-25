# A row filter added by an interceptor

MyBatis-Plus adds a condition on the department to every statement. The script tries
different kinds of statements and shows which ones return too much.

## Requirements

Docker, and access to Maven Central. The first run downloads the libraries.

## Run

    ./run.sh

## Expected output

    building (the first run downloads the libraries)
    The user belongs to department 10, which has the orders 1 and 2.
    == reading
    selectList()                              [1, 2]
    selectById(3)                             nothing
    WHERE status = 'new' OR status = 'paid'   [1, 2]
    customers JOIN orders                     [1, 2]
    UNION                                     [1, 2]
    subquery in the SELECT list               count 2
    a view of the table                       [1, 2, 3, 4]
    a copy of the table                       [1, 2, 3, 4]
    a mapper method with @InterceptorIgnore   [1, 2, 3, 4]
    plain JDBC on the same connection         [1, 2, 3, 4]
    == writing: order 4 belongs to department 20
    UPDATE                                    0 rows
    DELETE                                    0 rows
    INSERT for department 20                  1 rows
    == a form for order 1, in department 10, sends dept = 20 as well
    UPDATE with all fields of the form        1 rows, order 1 is now in department 20
    UPDATE with the status only               1 rows, order 1 is now in department 10
    == a background job, where there is no user
    selectList()                              [1, 2, 3, 4]
    == adding the condition yourself
    SELECT id FROM orders WHERE status = 'new' OR status = 'paid' AND dept = 10
                                              [1, 2, 3]
    SELECT id FROM orders WHERE (status = 'new' OR status = 'paid') AND dept = 10
                                              [1, 2]

## Clean up

The container is removed when the script ends. The image `maven:3.9-eclipse-temurin-21` stays.
