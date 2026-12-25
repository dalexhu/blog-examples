"""One order function, four small requests later. Each version adds a few lines to the last."""


def v1(o):
    if not o["items"]:
        raise ValueError("empty order")
    pay = sum(price * qty for price, qty in o["items"])
    return {"pay": pay, "status": "NEW"}


def v2(o):  # members get 10% off
    if not o["items"]:
        raise ValueError("empty order")
    pay = sum(price * qty for price, qty in o["items"])
    if o["member"]:
        pay = pay * 90 // 100
    return {"pay": pay, "status": "NEW"}


def v3(o):  # card payments over 1000 are reviewed
    if not o["items"]:
        raise ValueError("empty order")
    pay = sum(price * qty for price, qty in o["items"])
    if o["member"]:
        pay = pay * 90 // 100
    status = "NEW"
    if o["card"] and pay > 1000:
        status = "REVIEW"
    return {"pay": pay, "status": status}


def v4(o):  # a coupon takes 100 off, but not on top of the member price
    if not o["items"]:
        raise ValueError("empty order")
    pay = sum(price * qty for price, qty in o["items"])
    if o["member"]:
        pay = pay * 90 // 100
    status = "NEW"
    if o["card"] and pay > 1000:
        status = "REVIEW"
    if o["coupon"] and not o["member"]:
        pay = max(0, pay - 100)
    return {"pay": pay, "status": status}


def v5(o):  # orders from abroad pay 30 shipping, unless they reach 2000
    if not o["items"]:
        raise ValueError("empty order")
    pay = sum(price * qty for price, qty in o["items"])
    if o["member"]:
        pay = pay * 90 // 100
    status = "NEW"
    if o["card"] and pay > 1000:
        status = "REVIEW"
    if o["coupon"] and not o["member"]:
        pay = max(0, pay - 100)
    if o["abroad"] and pay < 2000:
        pay += 30
    return {"pay": pay, "status": status}
