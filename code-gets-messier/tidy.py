"""The rules of tangled.v5, one function each. The review now looks at the final amount."""


def goods(o):
    if not o["items"]:
        raise ValueError("empty order")
    return sum(price * qty for price, qty in o["items"])


def discount(o, amount):
    if o["member"]:
        return amount * 90 // 100
    if o["coupon"]:
        return max(0, amount - 100)
    return amount


def shipping(o, amount):
    return 30 if o["abroad"] and amount < 2000 else 0


def status(o, pay):
    return "REVIEW" if o["card"] and pay > 1000 else "NEW"


def order(o):
    amount = discount(o, goods(o))
    pay = amount + shipping(o, amount)
    return {"pay": pay, "status": status(o, pay)}
