# Why code keeps getting messier

One function that prices an order gets four small requests: a member discount, a
review for large card payments, a coupon, and shipping abroad. `tangled.py` keeps
every version. `tidy.py` has the same rules with one function each. `principles.py`
tries the five SOLID principles on them.

It shows that:

- every request raises the cyclomatic complexity of the one function
- splitting it does not remove complexity: the sum goes up, the largest part goes down
- both versions pass one test per rule, yet they disagree on some orders, because
  the review in the tangled version runs before the coupon and the shipping
- discounts in a list can grow without edits, but their order is a business decision,
  and every entry has to keep the same promise
- a carrier's reply read inside the rule gives a wrong total without an error, and
  breaks when the carrier changes; a small translator per carrier avoids both
- a report that depends on a wide interface needs a fake for methods it never calls

## Requirements

Docker, and internet access to download one Python package. No port is opened.

## Run

    ./run.sh

It takes a few seconds once the image is there.

## Expected output

    == cyclomatic complexity after each request
       v1: 3
       v2: 4
       v3: 6
       v4: 8
       v5: 10
    == the same rules, one function each
       goods 3, discount 3, shipping 3, status 3, order 1
       largest 3, sum 13
    == one test per rule
       tangled: 5 of 5 pass
       tidy: 5 of 5 pass
    == every combination, amounts 50 to 2500 in steps of 50
       800 orders: amount differs in 0, status differs in 6
       1000 card+abroad: pays 1030, tangled says NEW, tidy says REVIEW
       1050 card+coupon: pays 950, tangled says REVIEW, tidy says NEW
       1050 card+coupon+abroad: pays 980, tangled says REVIEW, tidy says NEW
       1100 card+coupon: pays 1000, tangled says REVIEW, tidy says NEW
       1100 member+card+abroad: pays 1020, tangled says NEW, tidy says REVIEW
       1100 member+card+coupon+abroad: pays 1020, tangled says NEW, tidy says REVIEW
    == open/closed: discounts in a list
       same amount as tidy.py in 800 of 800 orders
       member in a festival, 500: festival last 450, festival first 400
    == Liskov: None if it does not apply, otherwise 0 <= result <= amount
       member: kept
       coupon: kept
       festival: kept
       careless_coupon: broken, 0 -> -100, 50 -> -50
       forgetful_coupon: broken, 0 -> None, 50 -> None
    == dependency inversion: the carrier changes, the rule does not
       leaky: A 1030, A without service 999, B KeyError 'fee_cents'
       translated: A 1030, A without service NoService
       translated: B 1030, B without service NoService
       30.99 from A: ValueError 30.99 is not a whole amount
       30.99 from B: ValueError 30.99 is not a whole amount
    == interface segregation: a fake for a report that only calls find()
       Store: cannot be created, also needs archive, delete, save
       Reader: works, total 500

## Clean up

The container is removed when the script ends. The image `python:3.13-slim` stays.
