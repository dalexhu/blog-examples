# Two versions of a class, and only one is used

An old library carries an unpacked copy of Apache POI 3.15. The application uses
POI 5.2.3. Whether the export works depends on which jar is found first.

- `App.java` creates a small Excel file and prints which jar a class came from
- `find-duplicates.sh` lists jars that contain the same classes; it exits with 1
  if there are any, so it can fail a build

## Requirements

Docker, and access to Maven Central.

## Run

    ./run.sh

It takes less than a minute, most of it for the downloads.

## Expected output

    == without the old library
      application started
      exported
      ...
    == with it, found first
      application started
      escaped: java.lang.NoSuchMethodError: ...
      XMLHelper comes from old-report.jar
      StringUtil comes from old-report.jar

`dependency:tree` only shows POI 5.2.3, because nothing declares the copy.

## Clean up

The container is removed when the script ends. The image
`maven:3.9-eclipse-temurin-21` stays.
