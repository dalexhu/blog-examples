# The build stage runs on the builder's own architecture and its result is the same for every platform,
# so a multi-architecture image needs no emulation here.
FROM --platform=$BUILDPLATFORM alpine:3.22 AS build
COPY deps.txt /deps.txt
# Stands in for downloading dependencies: slow, and the same until deps.txt changes.
RUN sleep 10 && head -c 5000000 /dev/urandom > /deps.bin
COPY version.txt /version.txt
# Stands in for compiling.
RUN sleep 2 && head -c 5000000 /dev/urandom > /app.bin

FROM alpine:3.22
COPY --from=build /deps.bin /app.bin /version.txt /app/
CMD ["cat", "/app/version.txt"]
