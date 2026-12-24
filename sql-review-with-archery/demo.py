"""Runs inside the Archery container and talks to Archery over HTTP, as two people: dev and dba."""
import datetime
import glob
import json
import re
import time
import zipfile

import requests

WEB = "http://127.0.0.1:9123"


class Person:
    def __init__(self, name):
        self.name = name
        self.http = requests.Session()
        self.http.get(WEB + "/login/")
        self.form("/authenticate/", username=name, password="fake-" + name)
        token = requests.post(WEB + "/api/auth/token/", json={"username": name, "password": "fake-" + name}).json()
        self.auth = {"Authorization": "Bearer " + token["access"]}

    def form(self, path, **data):
        r = self.http.post(WEB + path, data=data, headers={"X-CSRFToken": self.http.cookies["csrftoken"]})
        try:
            return r.json()
        except ValueError:
            return {"status": r.status_code, "msg": "HTTP %s" % r.status_code}

    def api(self, method, path, body=None):
        r = requests.request(method, WEB + "/api/v1" + path, json=body, headers=self.auth)
        return r.status_code, r.json()


def ticket(sql, name="demo", **extra):
    """dev submits; returns the ticket id, its status and what the checker said"""
    code, body = dev.api("POST", "/workflow/", {"sql_content": sql, "workflow": {
        "workflow_name": name, "demand_url": "", "group_id": 1, "db_name": "shop", "is_backup": True,
        "engineer": "dev", "instance": 1, "is_offline_export": 0, **extra}})
    if code != 201:
        raise SystemExit("submit failed: %s" % body)
    review = body["review_content"]
    review = json.loads(review) if isinstance(review, str) else review
    says = [" ".join((r["errormessage"] or "").split()) for r in review if r["errlevel"]]
    return body["workflow"]["id"], body["workflow"]["status"], [s for s in says if s != "None"]


def approve(who, wid):
    return who.api("POST", "/workflow/audit/", {"engineer": who.name, "workflow_id": wid, "audit_remark": "demo",
                                               "workflow_type": 2, "audit_type": "pass"})


def execute(who, wid):
    who.api("POST", "/workflow/execute/", {"engineer": who.name, "workflow_id": wid, "workflow_type": 2,
                                          "mode": "auto"})
    for _ in range(60):
        time.sleep(1)
        row = who.api("GET", "/workflow/?id=%s" % wid)[1]["results"][0]
        if row["workflow"]["status"] in ("workflow_finish", "workflow_exception"):
            break
    return row["workflow"]["status"]


def run(sql):
    wid, status, says = ticket(sql)
    if status != "workflow_manreviewing":
        return wid, status + " " + "; ".join(says)
    approve(dba, wid)
    return wid, execute(dev, wid)


def rollback(wid):
    return [b for _, b in dba.http.get(WEB + "/sqlworkflow/backup_sql/?workflow_id=%s" % wid).json()["rows"]]


def query(who, sql, limit=100):
    r = who.form("/query/", instance_name="shop-primary", db_name="shop", tb_name="", sql_content=sql, limit_num=limit)
    return r["data"]["rows"] if r["status"] == 0 else "REFUSED: " + re.sub(r"\s+", " ", r["msg"])[:150]


def title(text):
    print("\n== " + text)


dev, dba = Person("dev"), Person("dba")
CUSTOMERS = "select id, name, level from customer order by id"

title("1. The checker")
for sql in ("DROP TABLE customer", "DELETE FROM customer", "ALTER TABLE customer ADD COLUMN note varchar(20)",
            "UPDATE customer SET level = 9 WHERE id = 1"):
    print("%-52s -> %s %s" % (sql, *ticket(sql)[1:]))

title("2. A change")
before = query(dba, CUSTOMERS)
wid, status, _ = ticket("UPDATE customer SET level = 9 WHERE id <= 2; DELETE FROM customer WHERE id = 3;")
print("submitted:", status)
print("dev approves own ticket:", *approve(dev, wid))
print("dev runs it unapproved:", *dev.api("POST", "/workflow/execute/", {
    "engineer": "dev", "workflow_id": wid, "workflow_type": 2, "mode": "auto"}))
print("dba approves:", *approve(dba, wid))
print("dev runs it:", execute(dev, wid))
print("rows now:", query(dba, CUSTOMERS))

title("3. The rollback, as another ticket")
undo = "\n".join(rollback(wid))
print(undo)
print("run:", run(undo)[1])
print("same rows as before:", query(dba, CUSTOMERS) == before)

title("4. One bad statement in the middle of a ticket")
wid, status = run("UPDATE customer SET level = 7 WHERE id = 1; "
                  "INSERT INTO customer (id, name, phone, level) SELECT 2, 'dup', '', 0 FROM customer WHERE id = 1; "
                  "UPDATE customer SET level = 7 WHERE id = 4;")
print("status:", status)
print("rows now:", query(dba, CUSTOMERS))

title("5. Rolling back a column")
wid, status = run("ALTER TABLE customer ADD COLUMN note varchar(20) NOT NULL DEFAULT '' COMMENT 'note'")
print("add column:", status, "| rollback:", rollback(wid))
wid, status = run("UPDATE customer SET note = 'typed by a person' WHERE id = 1")
wid, status = run("ALTER TABLE customer DROP COLUMN note")
print("drop column:", status, "| rollback:", rollback(wid))

title("6. What the rollback misses: rows removed by a foreign key")
wid, status = run("DELETE FROM customer WHERE id = 6")
undo = rollback(wid)
print("delete:", status, "| rollback:", undo)
run("\n".join(undo))
print("customer 6:", query(dba, "select id, name from customer where id = 6"),
      "| its two notes:", query(dba, "select * from customer_note where customer_id = 6"))

title("7. A query")
print("dev, no access yet:", query(dev, "select id, phone from customer"))
until = (datetime.date.today() + datetime.timedelta(days=30)).isoformat()
dev.form("/query/applyforprivileges/", title="demo", instance_name="shop-primary", group_name="shop", priv_type=1,
         **{"db_list[]": "shop"}, table_list="", valid_date=until, limit_num=3)
apply_id = dba.form("/query/applylist/", limit=1, offset=0, search="")["rows"][0]["apply_id"]
dba.form("/query/privaudit/", apply_id=apply_id, audit_status=1, audit_remark="demo")
print("dev asks for 100 rows, granted 3:", query(dev, "select id, phone from customer"))
for sql in ("select phone p from customer where id = 1", "select concat(phone, '') p from customer where id = 1",
            "select p from (select phone p from customer where id = 1) t",
            "select left(phone, 6) a, right(phone, 4) b from customer where id = 1",
            "select id from customer where phone = '5550000001'", "update customer set level = 0 where id = 1",
            "select * from other.secret"):
    print("%-70s -> %s" % (sql, query(dev, sql)))
log = dev.http.get(WEB + "/query/querylog/?limit=100&offset=0").json()
print("kept in the history: %s queries by dev; the latest: %s" % (
    log["total"], {k: log["rows"][0][k] for k in ("user_display", "sqllog", "effect_row")}))

title("8. An export, which is a ticket too")
wid, _, _ = ticket("select id, phone from customer", is_backup=False, is_offline_export=1, export_format="csv")
approve(dba, wid)
print("dev exports the same columns:", execute(dev, wid))
with zipfile.ZipFile(glob.glob("/opt/archery/downloads/DataExportFile/*.zip")[0]) as z:
    print(z.read(z.namelist()[0]).decode().strip())
