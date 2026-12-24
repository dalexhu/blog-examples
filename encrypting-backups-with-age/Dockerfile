FROM alpine:3.25
RUN apk add --no-cache age bash coreutils gzip jq sqlite
COPY backup.sh restore.sh /app/
