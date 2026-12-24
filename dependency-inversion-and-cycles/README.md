# Dependency inversion instead of a cycle

Orders must tell shipping about a cancellation, and shipping must read orders.
`before/` has both in one module, importing each other. `orders/` and `shipping/`
are two Maven modules: `orders` declares an interface, `shipping` implements it,
and Spring connects them at run time.

It shows that:

- two services that need each other in their constructors stop Spring from starting
- `@Lazy` makes it start, but the packages still form a cycle (ArchUnit finds it)
- with the interface it starts, and the upper module can still refuse the cancellation
- a missing or a second implementation is found at startup, not by the compiler
- an import in the wrong direction does not compile, and Maven refuses to add the
  dependency that would allow it

## Requirements

Docker, and internet access to download the libraries. No port is opened.

## Run

    ./run.sh

It takes about 15 seconds once the image is there.

## Expected output

The order of the lines may differ:

    == build and test (the first run downloads the libraries)
       constructor cycle: does not start, BeanCurrentlyInCreationException
       ArchUnit: Cycle detected: Slice orders -> Slice shipping -> Slice orders
       same cycle with @Lazy: starts
       with the interface: starts; A CANCELLED; B already shipped, stays PAID
       no implementation: does not start, NoSuchBeanDefinitionException
       two implementations: does not start, NoUniqueBeanDefinitionException
    == orders imports shipping
       does not compile: package example.shop.shipping does not exist
    == orders also declares shipping as a dependency
       Maven refuses: The projects in the reactor contain a cyclic reference

There is no database here. "Stays PAID" comes from the order of the two lines in
`OrderService.cancel`; with a database, put them in one transaction.

## Clean up

The container and the download cache are removed when the script ends. The image
`maven:3.9-eclipse-temurin-21` stays.
