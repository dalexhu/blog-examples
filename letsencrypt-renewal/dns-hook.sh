#!/bin/sh
# certbot calls this with the name and the value for the TXT record
exec python3 - <<P
import json, os, urllib.request
urllib.request.urlopen("http://${DNS}:8055/set-txt", json.dumps(
    {"host": "_acme-challenge.${CERTBOT_DOMAIN}.", "value": "${CERTBOT_VALIDATION}"}).encode())
P
