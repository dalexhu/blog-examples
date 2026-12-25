# What :key does in a list

Rows with a note that is kept inside each row. The script removes the first
row, updates something else on the page, uses the same key twice, and switches
a form from one person to another. It runs Vue in happy-dom, without a browser.

## Requirements

Docker, and access to the npm registry.

## Run

    ./run.sh

## Expected output

    == type a note for everybody, then remove Ann
    :key="index"   Bob="note for A"  Cy="note for B"
    :key="p.id"    Bob="note for B"  Cy="note for C"
    == change something else on the page
    :key="p.id"        rows created again: 0, notes: Ann="note for A"  Bob="note for B"  Cy="note for C", same input: true
    :key="random()"    rows created again: 3, notes: Ann=""  Bob=""  Cy="", same input: false
    == Ann and Bob have the same key
    swap them:     Bob="note for A"  Ann="note for B"  Cy="note for C"
      warning: none
    put Cy first:  Ann="note for A"  Cy="note for C"  Bob=""  Ann="note for B"
      warning: Duplicate keys found during update:1
    == one form, switch from Ann to Bob
    no key            Bob="note for A"
    :key="person.id"  Bob=""

## Clean up

The container is removed when the script ends. The image `node:24-alpine` stays.
