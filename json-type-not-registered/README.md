# JSON types that were not registered

Writes and reads objects of several types with Jackson 2 and Jackson 3, and shows what
happens when one of the types was forgotten.

## Requirements

Docker, and access to Maven Central. The first run downloads the libraries.

## Run

    ./run.sh

## Expected output

    building (the first run downloads the libraries)
    == @JsonSubTypes, and Fax is missing from the list
    write a Mail                      {"type":"mail","to":"ann"}
    write a Fax                       {"type":"App$Fax","number":"555"}
    read what was written             InvalidTypeIdException: Could not resolve type id 'App$Fax' as a subtype of `Message`: known type ids = [mail, sms]
    == a list of messages
    writeValueAsString(list)          [{"to":"ann"},{"number":"555"}]
    writerFor(List<Message>)          [{"type":"mail","to":"ann"},{"type":"sms","number":"555"}]
    == a deserializer that looks up the class
    the subclass is left as it is     ClassCastException: class com.fasterxml.jackson.databind.ObjectReader cannot be cast to class com.fasterxml.jackson.databind.ObjectMapper (com.fasterx...
    the same, without the cast        StackOverflowError
    the subclass has using = None     Square
    == a sealed interface
    Jackson 2, nothing registered     InvalidTypeIdException: Could not resolve type id 'cancelled' as a subtype of `Event`: known type ids = []
    Jackson 2, registered in a loop   Cancelled[id=7]
    Jackson 3, nothing registered     Cancelled[id=7]
    Jackson 2, written and read again all the same
    == two types with the same name: write one of each, and read them again
    Jackson 2, registered unchecked   Closed[id=1] and Closed[id=2]
    Jackson 3, nothing registered     Closed[id=1] and Closed[id=2]
    == checking the names first
    Event                             [created, paid, cancelled]
    Copied                            IllegalStateException: "opened" is used by Opened and Closed
    Blank                             IllegalStateException: NoText has no name
    Missing                           IllegalStateException: NoName has no name
    == a type from a newer version of the other side
    without a default                 InvalidTypeIdException: Could not resolve type id 'pigeon' as a subtype of `Message`: known type ids = [mail, sms]
    with defaultImpl                  Unknown[type=pigeon, rest={to=ann}]

## Clean up

The container is removed when the script ends. The image `maven:3.9-eclipse-temurin-21` stays.
