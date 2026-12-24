# Mailpit in development and test

Catches the mail an application sends, then checks it from an automated test.

The test sends two messages, as if from a "dev" and a "uat" environment, and then:

- waits for the message to a unique recipient through the API
- checks the recipient, the subject, the link in the text and the attachment
- checks that the two environments get different tags
- deletes only the messages it created
- checks that the API refuses requests without a login
- checks that the application's network has no route to an outside mail server

## Requirements

Docker with Compose v2. The images are `axllent/mailpit:v1.34.0` and `python:3.13-slim`.
All passwords and addresses here are fake.

## Run

```sh
./run.sh
```

## Expected output

After the Compose messages:

```
ok  recipient and subject
ok  link: https://app.example.test/reset?user=7&token=abc123
ok  attachment: guide.pdf 13 bytes
ok  tags: dev and uat are told apart by the sender address
ok  cleaned up
ok  API without a login: 401
ok  no route to an outside mail server: [Errno 101] Network is unreachable
```

`run.sh` returns a non-zero exit code if any check fails.

## Look at the web page

```sh
docker compose up --detach --wait mailpit
```

Open http://127.0.0.1:18025 and sign in as `tester` / `not-a-secret`.
Set `MAILPIT_WEB_PORT` if that port is taken.

## Clean up

`run.sh` removes the containers, networks and volume when it ends. After starting Mailpit by hand:

```sh
docker compose down --volumes
```
