#!/bin/bash
# Runs inside the container: the collection as it should be, and the ways it can be green for nothing.
set -eu
cp -r /src /w; cd /w
npm install -g --silent --no-audit --no-fund @usebruno/cli@4.4.0 > /dev/null 2>&1
node api.mjs & trap 'kill %1' EXIT
cd bruno
sleep 1

run() { # label, then the arguments for bru
  local label=$1; shift
  if bru run --env local "$@" > /tmp/log 2>&1; then r=green; else r=RED; fi
  printf '   %-44s %-6s %s requests\n' "$label" $r "$(grep -E 'Requests' /tmp/log | grep -oE '[0-9]+' | head -1)"
}
orders() { node -e "fetch('http://localhost:8080/count').then(r => r.json()).then(b => console.log('   orders in the system: ' + b.results))"; }

echo "== the collection"
orders
run 'everything' ; orders
run 'only what reads' --tags auth,read
run 'the orders folder, nobody logged in' orders

echo "== green or not?"
run 'a tag with a typing mistake' --tags auth,raed
run 'a tag with a typing mistake, no login' --tags raed
get=orders/get-order.bru
sed 's/{{orderId}}/{{ordreId}}/' $get | sed '/res.body/d' > orders/x.bru
run 'a wrong variable name, only status 200' _auth orders/x.bru
sed '/^  url/s/{{orderId}}/{{ordreId}}/' $get > orders/x.bru
run 'the same, and the body is checked' _auth orders/x.bru
sed 's/?status=OPEN//' orders/list-orders.bru > orders/x.bru; printf '\nparams:query {\n  status: OPEN\n}\n' >> orders/x.bru
run 'the filter only in params:query' _auth orders/x.bru
rm orders/x.bru

echo "== a write test stops half-way"
sed -i 's/eq TEST chair/eq TEST table/' orders/read-it-back.bru
run 'the steps after it still run'; orders
run 'with --bail, stopping there' --bail; orders

echo "== where does the token end up?"
sed -i 's/bru.setVar("token"/bru.setEnvVar("token"/' _auth/login.bru
run 'login with setEnvVar' _auth
echo "   lines with the token in environments/local.bru: $(grep -c 'secret-token' environments/local.bru || true)"

echo "== coverage"
cd ..; node coverage.mjs
