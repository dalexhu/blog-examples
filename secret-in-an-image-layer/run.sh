#!/bin/bash
# A secret is used during a build. Is it still in the image? Needs only Docker.
set -euo pipefail
cd "$(dirname "$0")"
name=secret-demo-$$
tmp=$(mktemp -d)
trap 'docker images -q "$name" | sort -u | xargs docker rmi -f >/dev/null 2>&1 || true; rm -r "$tmp"' EXIT
secret=demo-token-$RANDOM$RANDOM # made up, and new each time
mkdir "$tmp/app"; printf '%s' "$secret" > "$tmp/app/token.txt"; echo 'console.log("hello")' > "$tmp/app/app.js"

# Look for the secret in everything that docker save writes: layers, history and settings.
search() {
  docker save "$name:$1" | docker run --rm -i -e secret="$secret" alpine:3.22 sh -euc '
    mkdir /x; cd /x; tar xf -
    layers=0; other=0
    for f in $(find . -type f); do
      if tar tf "$f" >/dev/null 2>&1; then { zcat "$f" 2>/dev/null || cat "$f"; } | grep -qF "$secret" && layers=1
      else grep -qF "$secret" "$f" && other=1; fi
    done
    [ $layers = 1 ] && printf "in a layer" ; [ $other = 1 ] && printf "in the history or settings"; [ $layers$other = 00 ] && printf "not found"; true'
}
try() { # tag, label, extra build options; the Dockerfile comes from standard input
  local tag=$1 label=$2; shift 2
  if [ "$tag" = ignore ]; then echo token.txt > "$tmp/app/.dockerignore"; else rm -f "$tmp/app/.dockerignore"; fi
  docker build -q --no-cache -t "$name:$tag" -f - "$@" "$tmp/app" >/dev/null 2>"$tmp/err" || { cat "$tmp/err"; exit 1; }
  printf '%-38s%-26s%s\n' "$label" "$(docker run --rm "$name:$tag" sh -c 'cat /app/token.txt 2>/dev/null >&2 && echo "file is there" || echo "no file"')" "$(search "$tag")"
}
printf '%-38s%-26s%s\n' '' 'in the container' 'in the image'
try copy 'COPY, then rm' <<'D'
FROM alpine:3.22
WORKDIR /app
COPY token.txt .
RUN wc -c < token.txt
RUN rm token.txt
D
try all 'COPY . . and nothing else' <<'D'
FROM alpine:3.22
WORKDIR /app
COPY . .
D
try arg 'ARG' --build-arg TOKEN="$secret" <<'D'
FROM alpine:3.22
ARG TOKEN
RUN echo "${#TOKEN}"
D
try env 'ENV, emptied later' --build-arg TOKEN="$secret" <<'D'
FROM alpine:3.22
ARG TOKEN
ENV TOKEN=$TOKEN
RUN echo "${#TOKEN}"
ENV TOKEN=
D
try stage 'COPY in an earlier stage' <<'D'
FROM alpine:3.22 AS build
WORKDIR /app
COPY . .
RUN wc -c < token.txt
FROM alpine:3.22
COPY --from=build /app/app.js /app/
D
try stagearg 'ARG in an earlier stage' --build-arg TOKEN="$secret" <<'D'
FROM alpine:3.22 AS build
ARG TOKEN
RUN echo "${#TOKEN}" > /length
FROM alpine:3.22
COPY --from=build /length /
D
try ignore 'COPY . . with a .dockerignore' <<'D'
FROM alpine:3.22
WORKDIR /app
COPY . .
D
try mount 'RUN --mount=type=secret' --secret id=token,src="$tmp/app/token.txt" <<'D'
FROM alpine:3.22
RUN --mount=type=secret,id=token wc -c < /run/secrets/token
D
try written 'the same, but written to a file' --secret id=token,src="$tmp/app/token.txt" <<'D'
FROM alpine:3.22
RUN --mount=type=secret,id=token cp /run/secrets/token /etc/npmrc
RUN rm /etc/npmrc
D
echo '== docker history shows the ARG'
docker history --no-trunc --format '{{.CreatedBy}}' "$name:arg" | grep -m1 'RUN.*TOKEN=' | sed "s/$secret/<the secret>/g; s/ -c .*/ -c .../"
