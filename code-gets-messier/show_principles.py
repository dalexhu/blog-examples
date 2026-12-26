import principles as p
import tidy
from show import orders

plain = {"items": [(500, 1)], "member": False, "card": False, "coupon": False, "abroad": False}
amounts = range(50, 2501, 50)


def attempt(f, *args):
    try:
        return f(*args)
    except Exception as e:
        return f"{type(e).__name__} {e}".strip()


print("== open/closed: discounts in a list")
same = sum(p.discount(o, tidy.goods(o)) == tidy.discount(o, tidy.goods(o)) for o in orders(amounts))
print(f"   same amount as tidy.py in {same} of 800 orders")
both = plain | {"member": True, "festival": True}
print(f"   member in a festival, 500: festival last {p.discount(both, 500, (p.member, p.coupon, p.festival))}, "
      f"festival first {p.discount(both, 500, (p.festival, p.member, p.coupon))}")

print("== Liskov: None if it does not apply, otherwise 0 <= result <= amount")
on = plain | {"member": True, "coupon": True, "festival": True}
for rule, kept in ((p.member, True), (p.coupon, True), (p.festival, True), (p.careless_coupon, False), (p.forgetful_coupon, False)):
    bad = p.broken_promises(rule, on, [0, *amounts]) + p.broken_promises(rule, plain, [0, *amounts], applies=False)
    assert (not bad) == kept, (rule.__name__, bad)
    print(f"   {rule.__name__}: " + ("kept" if not bad else "broken, " + ", ".join(f"{a} -> {after}" for a, after in bad)))

print("== dependency inversion: the carrier changes, the rule does not")
a, a_none = {"fee_cents": 3000}, {"fee_cents": -1}
b, b_none = {"price": "30.00", "available": True}, {"price": "0", "available": False}
print(f"   leaky: A {attempt(p.leaky_total, 1000, a)}, A without service {attempt(p.leaky_total, 1000, a_none)}, "
      f"B {attempt(p.leaky_total, 1000, b)}")
for name, translate, reply, none in (("A", p.carrier_a, a, a_none), ("B", p.carrier_b, b, b_none)):
    print(f"   translated: {name} {attempt(p.total, 1000, lambda: translate(reply))}, "
          f"{name} without service {attempt(p.total, 1000, lambda: translate(none))}")
print(f"   30.99 from A: {attempt(p.carrier_a, {'fee_cents': 3099})}")
print(f"   30.99 from B: {attempt(p.carrier_b, {'price': '30.99', 'available': True})}")

print("== interface segregation: a fake for a report that only calls find()")


def find(self, day):
    return [plain]


for base in (p.Store, p.Reader):
    fake = type("Fake", (base,), {"find": find})
    missing = sorted(fake.__abstractmethods__)
    result = attempt(lambda: p.daily_total(fake(), "today"))
    print(f"   {base.__name__}: " + (f"cannot be created, also needs {', '.join(missing)}" if missing else f"works, total {result}"))
