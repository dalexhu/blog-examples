#!/bin/sh
# Forced command for the assistant's key on a server: a short list of things to read, and nothing else.
case "$SSH_ORIGINAL_COMMAND" in
  "status")     echo "app: $(cat /srv/app/state)" ;;
  "log")        tail -n 20 /srv/app/app.log ;;
  *)            echo "not on the list for this key: $SSH_ORIGINAL_COMMAND" >&2; exit 126 ;;
esac
