# A stored object after an upgrade

Compiles two versions of the same class, writes an object with one and reads it with the
other, with Java serialization and with JSON.

## Requirements

Docker, and access to Maven Central. The first run downloads the libraries.

## Run

    ./run.sh

## Expected output

    == Java serialization, no serialVersionUID
    nothing changed                             name=ann, age=30
    a field was added                           InvalidClassException: User; local class incompatible
    a public method was added                   InvalidClassException: User; local class incompatible
    a private method was added                  name=ann, age=30
    == with serialVersionUID = 1L
    a field was added                           name=ann, age=30, city=null
    a field was removed                         name=ann
    a field was renamed                         fullName=null, age=30
    int became long                             InvalidClassException: User; incompatible types for field age
    int became Integer                          InvalidClassException: User; incompatible types for field age
    the version is now 2L                       InvalidClassException: User; local class incompatible
    the class was renamed                       ClassNotFoundException: User
    a field that is not Serializable            NotSerializableException: java.lang.Object
    == a record, no serialVersionUID
    a component was added                       User[name=ann, age=30, city=null]
    == JSON with a plain ObjectMapper (Jackson 2)
    new code reads old data (field added)       NewUser[name=ann, age=30, city=null]
    old code reads new data (field added)       UnrecognizedPropertyException: Unrecognized field "city" (class Demo$OldUser), not marked as ...
    the same with Jackson 3                     OldUser[name=ann, age=30]
    the same, unknown fields ignored            OldUser[name=ann, age=30]
    a field was renamed, unknown ignored        Renamed[fullName=null, age=30]
    renamed, with @JsonAlias                    Alias[fullName=ann, age=30]
    == fields that should not be stored
    JSON                                        {"a":"secret"}
    Java serialization                          transient=null, @JsonIgnore=secret

## Clean up

The container is removed when the script ends. The image `maven:3.9-eclipse-temurin-21` stays.
