"""Send mail to Mailpit, find it through the API, check it, clean up."""
import base64
import errno
import json
import os
import re
import smtplib
import socket
import time
import urllib.error
import urllib.parse
import urllib.request
import uuid
from email.message import EmailMessage

API = os.environ["MAILPIT_API"]
SMTP = (os.environ["SMTP_HOST"], int(os.environ["SMTP_PORT"]))
LOGIN = base64.b64encode(
    f"{os.environ['MAILPIT_USER']}:{os.environ['MAILPIT_PASSWORD']}".encode()).decode()


def api(path, method="GET", login=True):
    request = urllib.request.Request(API + path, method=method)
    if login:
        request.add_header("Authorization", "Basic " + LOGIN)
    with urllib.request.urlopen(request, timeout=5) as response:
        return response.read()


def search_path(query):
    return "/search?query=" + urllib.parse.quote(query)


def wait_for_one(query, seconds=10):
    """Mail is often sent in the background, so poll instead of sleeping."""
    deadline = time.monotonic() + seconds
    while time.monotonic() < deadline:
        found = json.loads(api(search_path(query)))["messages"]
        if found:
            assert len(found) == 1, f"expected one message, got {len(found)}"
            return json.loads(api("/message/" + found[0]["ID"]))
        time.sleep(0.2)
    raise AssertionError(f"no message for {query!r} within {seconds}s")


def send_reset_mail(env, to):
    """Stands in for the application under test."""
    mail = EmailMessage()
    mail["From"] = f"app+{env}@example.test"   # Mailpit turns "+dev" into a tag
    mail["To"] = to
    mail["Subject"] = "Reset your password"
    mail.set_content("Open this link:\nhttps://app.example.test/reset?user=7&token=abc123\n")
    mail.add_attachment(b"%PDF-1.4 fake", maintype="application",
                        subtype="pdf", filename="guide.pdf")
    with smtplib.SMTP(*SMTP, timeout=5) as smtp:
        smtp.send_message(mail)


def main():
    # A new address for every run: parallel tests never see each other's mail.
    to = f"user-{uuid.uuid4().hex[:8]}@dev.invalid"
    query = f"to:{to}"
    other = f"user-{uuid.uuid4().hex[:8]}@uat.invalid"
    try:
        send_reset_mail("dev", to)
        send_reset_mail("uat", other)

        mail = wait_for_one(query)
        assert [r["Address"] for r in mail["To"]] == [to]
        assert mail["Subject"] == "Reset your password"
        print("ok  recipient and subject")

        link = re.search(r"https://\S+", mail["Text"]).group()
        assert link == "https://app.example.test/reset?user=7&token=abc123", link
        print("ok  link:", link)

        part = mail["Attachments"][0]
        assert part["FileName"] == "guide.pdf"
        assert api(f"/message/{mail['ID']}/part/{part['PartID']}") == b"%PDF-1.4 fake"
        print("ok  attachment:", part["FileName"], part["Size"], "bytes")

        assert mail["Tags"] == ["dev"], mail["Tags"]
        assert wait_for_one(f"to:{other}")["Tags"] == ["uat"]
        print("ok  tags: dev and uat are told apart by the sender address")
    finally:
        # Delete only what this test created, never the whole mailbox.
        for address in (to, other):
            api(search_path(f"to:{address}"), "DELETE")
    assert json.loads(api(search_path(query)))["messages"] == []
    print("ok  cleaned up")

    try:
        api("/messages", login=False)
        raise SystemExit("the API answered without a login")
    except urllib.error.HTTPError as error:
        assert error.code == 401
        print("ok  API without a login: 401")

    try:
        socket.create_connection(("192.0.2.25", 25), timeout=3).close()
        raise SystemExit("this container can reach the outside")
    except OSError as error:
        # A timeout would not prove anything; "no route" does.
        assert error.errno == errno.ENETUNREACH, error
        print("ok  no route to an outside mail server:", error)


main()
