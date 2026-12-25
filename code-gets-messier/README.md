# Why code keeps getting messier

One function that prices an order gets four small requests: a member discount, a
review for large card payments, a coupon, and shipping abroad. `tangled.py` keeps
every version. `tidy.py` has the same rules with one function each.

It shows that:

- every request raises the cyclomatic complexity of the one function
- splitting it does not remove complexity: the sum goes up, the largest part goes down
- both versions pass one test per rule, yet they disagree on some orders, because
  the review in the tangled version runs before the coupon and the shipping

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

## Clean up

The container is removed when the script ends. The image `python:3.13-slim` stays.
