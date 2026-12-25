from itertools import product

from radon.complexity import cc_visit

import tangled
import tidy


def complexity(path):
    with open(path) as source:
        return {f.name: f.complexity for f in cc_visit(source.read())}


def orders(amounts):
    for amount, member, card, coupon, abroad in product(amounts, *[(False, True)] * 4):
        yield {"items": [(amount, 1)], "member": member, "card": card,
               "coupon": coupon, "abroad": abroad}


def describe(o):
    yes = [k for k in ("member", "card", "coupon", "abroad") if o[k]]
    return f"{o['items'][0][0]} {'+'.join(yes)}"


def main():
    print("== cyclomatic complexity after each request")
    for name, value in complexity("tangled.py").items():
        print(f"   {name}: {value}")

    print("== the same rules, one function each")
    parts = complexity("tidy.py")
    print("   " + ", ".join(f"{k} {v}" for k, v in parts.items()))
    print(f"   largest {max(parts.values())}, sum {sum(parts.values())}")

    print("== one test per rule")
    base = {"items": [(500, 1)], "member": False, "card": False, "coupon": False, "abroad": False}
    cases = [({}, 500, "NEW"), ({"member": True}, 450, "NEW"), ({"coupon": True}, 400, "NEW"),
             ({"abroad": True}, 530, "NEW"),
             ({"card": True, "items": [(1500, 1)]}, 1500, "REVIEW")]
    for f in (tangled.v5, tidy.order):
        passed = sum(f(base | change) == {"pay": pay, "status": state} for change, pay, state in cases)
        print(f"   {f.__module__}: {passed} of {len(cases)} pass")

    print("== every combination, amounts 50 to 2500 in steps of 50")
    total, pay_differs, status_differs = 0, 0, []
    for o in orders(range(50, 2501, 50)):
        total += 1
        a, b = tangled.v5(o), tidy.order(o)
        pay_differs += a["pay"] != b["pay"]
        if a["status"] != b["status"]:
            status_differs.append((describe(o), a, b))
    print(f"   {total} orders: amount differs in {pay_differs}, status differs in {len(status_differs)}")
    for text, a, b in status_differs:
        print(f"   {text}: pays {a['pay']}, tangled says {a['status']}, tidy says {b['status']}")


if __name__ == "__main__":
    main()
