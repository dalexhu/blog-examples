# Is the build secret still in the image?

Builds small images that use a secret in different ways, and then searches for it in
everything that `docker save` writes. The secret is made up and different each time.

## Requirements

Docker with BuildKit, and bash on your computer.

## Run

    ./run.sh

## Expected output

                                          in the container          in the image
    COPY, then rm                         no file                   in a layer
    COPY . . and nothing else             file is there             in a layer
    ARG                                   no file                   in the history or settings
    ENV, emptied later                    no file                   in the history or settings
    COPY in an earlier stage              no file                   not found
    ARG in an earlier stage               no file                   not found
    COPY . . with a .dockerignore         no file                   not found
    RUN --mount=type=secret               no file                   not found
    the same, but written to a file       no file                   in a layer
    == docker history shows the ARG
    RUN |1 TOKEN=<the secret> /bin/sh -c ...

## Clean up

The images are removed when the script ends. `alpine:3.22` and the build cache stay.
The cache only contains made-up secrets.
