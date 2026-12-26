# Is this PDF report easy to read? Let a script look first

The same 40 rows in two JasperReports templates: `before.jrxml`, as such a report is
often written, and `after.jrxml`, which follows a few layout rules. `check.py` reads
the finished PDFs and lists what is wrong. Two more versions show repairs that break
something else. A final negative control swaps S-002 for another S-001 without changing the row count.

- [before.jrxml](before.jrxml) and [after.jrxml](after.jrxml): the templates
- [check.py](check.py): the rules. The positions of the columns are at the top.
- [data.csv](data.csv): the rows, made up

## Requirements

Docker. The first run downloads the images, the Java libraries and pdfplumber.

## Run

    ./run.sh            # check only
    ./run.sh /tmp/pdfs  # also keep the PDFs in this folder

## Expected output

    == before.jrxml, as it is often written
      ok    sample IDs and counts
      FAIL  all text is there                 S-003 lost 11 of 16 words
      FAIL  no "null"                         37 times
      FAIL  column titles on every page       missing on page 2
      FAIL  page numbers                      Page 1 of 1
      FAIL  columns do not touch              95.01Pass
      FAIL  decimal points line up            weight: 14 pt apart; purity: 14 pt apart
      ok    table lines are complete
      ok    no text below 8 pt
      FAIL  contrast at least 4.5             2.85
      ok    text stays inside the margins
      ok    fonts are embedded
      FAIL  dates are YYYY-MM-DD              03/04/2026
      FAIL  the time has a time zone          0000-00-00 00:00:00
      2 pages, 9 problems
    == after.jrxml, following the rules
      ok    sample IDs and counts
      ok    all text is there
      ok    no "null"
      ok    column titles on every page
      ok    page numbers
      ok    columns do not touch
      ok    decimal points line up
      ok    table lines are complete
      ok    no text below 8 pt
      ok    contrast at least 4.5
      ok    text stays inside the margins
      ok    fonts are embedded
      ok    dates are YYYY-MM-DD
      ok    the time has a time zone
      2 pages, 0 problems
    == after.jrxml, but long text shrinks to fit
      ok    sample IDs and counts
      ok    all text is there
      ok    no "null"
      ok    column titles on every page
      ok    page numbers
      ok    columns do not touch
      ok    decimal points line up
      ok    table lines are complete
      FAIL  no text below 8 pt                5.0 pt
      ok    contrast at least 4.5
      ok    text stays inside the margins
      ok    fonts are embedded
      ok    dates are YYYY-MM-DD
      ok    the time has a time zone
      2 pages, 1 problems
    == after.jrxml, but only the long cell grows
      ok    sample IDs and counts
      ok    all text is there
      ok    no "null"
      ok    column titles on every page
      ok    page numbers
      ok    columns do not touch
      ok    decimal points line up
      FAIL  table lines are complete          1 stop halfway
      ok    no text below 8 pt
      ok    contrast at least 4.5
      ok    text stays inside the margins
      ok    fonts are embedded
      ok    dates are YYYY-MM-DD
      ok    the time has a time zone
      2 pages, 1 problems
    == 94.125 with two decimals
      Java, DecimalFormat                 94.12
      Java, DecimalFormat with HALF_UP    94.13
      JavaScript, toFixed(2)              94.13
      on the page above                   94.12
      FAIL  sample IDs and counts             missing 1 x S-002; extra 1 x S-001

## Clean up

The container and its image are removed when the script ends. The base images stay,
and so does Docker's build cache. If you gave a folder, delete it when you are done.
