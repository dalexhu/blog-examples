# A version for every frontend build

Builds a small Vite project twice, with the same source and two versions, and
counts the JavaScript files that got a new name. A renamed file is not in
any browser's cache yet.

- `VERSION_IN=code`: Vite's `define` puts the version in the JavaScript
- `VERSION_IN=html`: a small plugin in `vite.config.js` puts it in a `<meta>` tag
  and in `version.json`

`src/update-check.js` compares the open page with `version.json` and tells the
user when a newer version is out.

## Requirements

Docker, and access to the npm registry.

## Run

    ./run.sh

To test the update notice, built for a site below `/shop/`:

    ./test.sh

## Expected output

    version in the code: 6 of 6 files have a new name
    version in the html: 0 of 6 files have a new name

It then shows why: a page imports the entry by its name, so a new name for the
entry changes the page as well.

## Clean up

The container is removed when the script ends, and nothing is written to this
directory. The image `node:22-alpine` stays.
