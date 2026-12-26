# Tests that follow the standard and find nothing

A small Spring Boot program that takes orders, and two sets of tests for it. One follows a
testing standard to the letter, the other changes three of its rules. [demo.sh](demo.sh)
plants four mistakes in the program, one at a time, and shows which tests notice.

- [App.java](src/main/java/demo/App.java): the program
- [AsWrittenTest](src/test/java/demo/AsWrittenTest.java): rollback after every test, one user with every role
- [ChangedTest](src/test/java/demo/ChangedTest.java): really commits, reads back what was saved, and tries a user who may not
- [ContextsTest](src/test/java/demo/ContextsTest.java): how often the application starts
- [OrderOneTest](src/test/java/demo/OrderOneTest.java): a test that relies on a row in a shared database

## Requirements

Docker. The first run downloads Maven's image and the
Spring Boot libraries.

## Run

    ./run.sh

## Expected output

    == four mistakes, one at a time
                                                  as written   changed
      correct code                                passes       passes
      create() lost its @Transactional            passes       mailsTheCustomer, savesWhatWasOrdered
      the note is not saved                       passes       savesWhatWasOrdered
      the mail goes to the wrong address          passes       mailsTheCustomer
      delete() lost its permission check          passes       othersMayNot
      mails sent during the tests as written      0
    == five test classes, how often does the application start?
      all with the same settings                  1
      each with a property or a mock of its own   5
    == the tests use whatever database the settings name
      readsOrderOne, an empty database            readsOrderOne
      readsOrderOne, the shared database          passes
      ChangedTest, the shared database            refusing to delete rows in jdbc:h2:file:/tmp/shared
      orders still there                          3 of 3

## Clean up

The container and its image are removed when the script ends. The Maven image stays,
and so does Docker's build cache.
