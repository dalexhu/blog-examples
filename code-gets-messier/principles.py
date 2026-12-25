"""Five old principles, each tried on the order rules of tidy.py."""
from abc import ABC, abstractmethod
from decimal import Decimal

import tidy


# Open/closed: a new discount is a new function and one entry in the list.
def member(o, amount):
    return amount * 90 // 100 if o["member"] else None


def coupon(o, amount):
    return max(0, amount - 100) if o["coupon"] else None


def festival(o, amount):
    return amount * 80 // 100 if o.get("festival") else None


def discount(o, amount, rules=(member, coupon)):
    for rule in rules:
        after = rule(o, amount)
        if after is not None:
            return after
    return amount


# Liskov: whatever is in the list has to keep the same promise.
def careless_coupon(o, amount):
    return amount - 100 if o["coupon"] else None


def broken_promises(rule, o, amounts):
    return [a for a in amounts if not 0 <= rule(o, a) <= a]


# Dependency inversion: the rule asks for a fee and does not know who answers.
class NoService(Exception):
    pass


def total(amount, fee):
    return amount + fee()


def carrier_a(reply):  # cents, and -1 means "we do not deliver there"
    if reply["fee_cents"] < 0:
        raise NoService
    return reply["fee_cents"] // 100


def carrier_b(reply):  # a decimal string and a flag
    if not reply["available"]:
        raise NoService
    return int(Decimal(reply["price"]))


def leaky_total(amount, reply):  # reads carrier A's reply right in the rule
    return amount + reply["fee_cents"] // 100


# Interface segregation: a report that only reads should not depend on writing.
class Reader(ABC):
    @abstractmethod
    def find(self, day): ...


class Store(Reader):
    @abstractmethod
    def save(self, order): ...

    @abstractmethod
    def delete(self, order): ...

    @abstractmethod
    def archive(self, day): ...


def daily_total(reader, day):
    return sum(tidy.order(o)["pay"] for o in reader.find(day))
