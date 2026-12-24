# Layers in a modular monolith

A small shop in six Maven modules that ship as one program:

    app                      entry point, and the dashboard that reads everything
    billing    shipping      side by side: neither may use the other
    orders
    org                      users: every business module needs them
    foundation               knows no business

Inside a module, the layers are `controller`, `service` and `mapper`.

It shows that:

- using the module beside you does not compile
- a controller that skips the service does compile, and a test catches it
- a module can use one its pom never mentions, because Maven passes
  dependencies on; a test catches that too
- `classpath:mapper/*.xml` finds the files of one module only, `classpath*:` finds all
- building only the top module takes the lower ones from the local repository,
  so your change is silently missing; `-am` builds them too

## Requirements

Docker, and internet access to download the libraries. No port is opened.

## Run

    ./run.sh

It takes about 20 seconds once the image is there.

## Expected output

    == build and test (the first run downloads the libraries)
       controller -> service -> mapper holds in every module
       dashboard: order 1, user 7, $42 | invoice $42 | shipping order 1
       every module declares what it uses: [foundation, org, orders, billing, shipping, app]
       mapper files found: classpath: 1, classpath*: 2
       no module uses another module's mapper
    == billing uses shipping, the module beside it
       compiler: package example.shop.shipping.service does not exist
    == a controller calls the mapper directly
       compiler: nothing to say
       test: Architecture Violation ...
    == billing uses org, which its pom does not list
       compiler: nothing to say
       test: billing uses org but its pom does not say so
    == change foundation, then build only the app
       -pl app:     invoice $42
       -pl app -am: invoice CAD 42

The mappers are plain classes that return fixed values. There is no database and
no web server, and the services create each other with `new` to keep it short.
How a lower module calls an upper one is in
[dependency-inversion-and-cycles](../dependency-inversion-and-cycles/).

## Clean up

The container and the download cache are removed when the script ends. The image
`maven:3.9-eclipse-temurin-21` stays.
