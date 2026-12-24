# An edit form and the row behind it

Copies a reactive row in four ways, edits the copy, and looks at the list. Then
it checks when "you have unsaved changes" is wrong. It uses Vue's reactivity
without a browser.

## Requirements

Docker, and access to the npm registry.

## Run

    ./run.sh

## Expected output

    == open the form, change name and town, press Cancel
    form = row              the list shows: Valve, York
    { ...row }              the list shows: Pump, York
    JSON there and back     the list shows: Pump, Leeds
    structuredClone(toRaw)  the list shows: Pump, Leeds
    == what a copy keeps
    JSON:            due is a String, "note" is gone
    structuredClone: due is a Date, "note" is there
    structuredClone(row) without toRaw: DataCloneError: #<Object> could not be cloned.
    plain object with a reactive part:  true -> DataCloneError: #<Object> could not be cloned.
    == are there unsaved changes?
    typed something and deleted it: true
    same values, other key order:   true
    normalised first:               false
    after saving, old baseline:     true
    after saving, new baseline:     false

## Clean up

The container is removed when the script ends. The image `node:24-alpine` stays.
