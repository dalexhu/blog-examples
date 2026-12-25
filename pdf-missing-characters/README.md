# Emoji that vanish from a PDF without an error

JasperReports writes one line with emoji, French and Polish characters to a
PDF. `pdftotext` then reads back what is really in the file.

- without a font, emoji and other characters outside a Western European encoding are gone
- a color emoji font on the system doesn't help, and named in the report it loses the whole line
- the same color font in a font extension makes the export fail
- a font set of DejaVu Sans and the black outline font Noto Emoji keeps every character
- `CanDisplay.java` asks a font file which characters it doesn't have

## Requirements

Docker, and access to Maven Central, the Alpine packages and the npm registry.

## Run

    ./run.sh

It takes about a minute the first time.

## Expected output

    text: ✅ Done ⚠ Check 🔥 Hot, café, Łódź, €5
    == no font chosen
      exported without an error
      in the PDF: Done Check Hot, café, ód, €5
      font: Helvetica, embedded: no
    ...
    == font set: Latin first, then black outline emoji
      exported without an error
      in the PDF: ✅ Done ⚠ Check 🔥 Hot, café, Łódź, €5

The fonts aren't part of this repository. DejaVu and Noto Color Emoji come from
Alpine packages, Noto Emoji from the npm package `@expo-google-fonts/noto-emoji`.

## Clean up

The image built here is removed when the script ends. The base images
`maven:3.9-eclipse-temurin-21` and `eclipse-temurin:21-jre-alpine` stay.
