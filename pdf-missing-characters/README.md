# Characters that vanish from a PDF without an error

JasperReports writes one line with Chinese, Polish and French characters to a
PDF. `pdftotext` then reads back what is really in the file.

- without a font, the characters outside a Western European encoding are gone
- installing a font and naming it in the report changes nothing
- a font extension (`fonts/`) puts the font into the PDF
- a font set fills the gaps of one font with another
- `CanDisplay.java` asks a font file which characters it doesn't have

## Requirements

Docker, and access to Maven Central and the Alpine packages.

## Run

    ./run.sh

It takes about a minute the first time.

## Expected output

    text: Order 订单 42, café, Łódź, €5
    == no font chosen
      exported without an error
      in the PDF: Order 42, café, ód, €5
      font: Helvetica, embedded: no
    ...
    == font set: Latin first, then Chinese
      exported without an error
      in the PDF: Order 订单 42, café, Łódź, €5

The fonts, DejaVu and Droid Sans Fallback, come from Alpine packages and aren't
part of this repository.

## Clean up

The image built here is removed when the script ends. The base images
`maven:3.9-eclipse-temurin-21` and `eclipse-temurin:21-jre-alpine` stay.
