# Saving a form with several sections

A small model of a form that shows one section at a time, and a server that
keeps the report. The script compares what to save, what happens after a failed
request, and what happens when two people save. It has no user interface.

## Requirements

Docker.

## Run

    ./run.sh

## Expected output

    == edit water, look at colour, edit density, then save once
    the visible section               water 10, density 21, colour: value null, tester null, date null
    every section that was opened     water 11, density 21, colour: value null, tester Ann, date 2026-01-15
    every section that was edited     water 11, density 21, colour: value null, tester null, date null
    == the save fails, water is changed back to 10, then density is saved
    report changed before the request water 11
    report changed after the answer   water 10
    == two people open the report, one saves water = 11, the other density = 21
    send the whole report             water 10, density 21
    send only the edited sections     water 11, density 21

## Clean up

The container is removed when the script ends. The image `node:24-alpine` stays.
