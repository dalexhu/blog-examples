# The annotation that was never checked

Sends requests that should be refused to a small Spring Boot application and shows which
ones are saved anyway. Then it shows which values each annotation accepts.

## Requirements

Docker, and access to Maven Central. The first run downloads the libraries.

## Run

    ./run.sh

## Expected output

    building (the first run downloads the libraries)
    == a request that should be refused
    no @Valid on the parameter                          200 saved
    @Valid on the parameter                             400
    bad object inside, field without @Valid             200 saved
    bad object inside, field with @Valid                400
    bad object in a list, List<@Valid Item>             400
    the object inside is missing, field with @Valid     200 saved
    the body is a list, @Valid List<Customer>           400
    the body is a list, List<@Valid Customer>           400
    @Validated(Create), blank name without a group      200 saved
    @Validated(Create, Default), the same               400
    ?page=0 with @Min(1), nothing on the class          400
    ?page=0 with @Min(1), @Validated on the class       500
    the same, the exception is handled                  400
    service with @Validated, called from outside        500
    service with @Validated, called by itself           200 saved
    == which values pass?
                NotNull   NotEmpty  NotBlank  Size(min=2)   Pattern([a-z]+)   Email
    null        refused   refused   refused   passes        passes            passes
    ""          passes    refused   refused   refused       refused           passes
    "  "        passes    passes    refused   passes        refused           refused
    "a@b"       passes    passes    passes    passes        refused           passes
    == quantity is missing in the JSON (plain Jackson)
    @NotNull int                                        Primitive[quantity=0] passes
    @NotNull int, Jackson 3 as it comes                 MismatchedInputException
    @NotNull Integer                                    Boxed[quantity=null] refused

## Clean up

The container is removed when the script ends. The image `maven:3.9-eclipse-temurin-21` stays.
