#!/bin/bash
# Runs inside the container: the collection as it should be, and the ways it can be green for nothing.
set -eu
cp -r /src /w; cd /w
npm install -g --silent --no-audit --no-fund @usebruno/cli@4.4.0 > /dev/null 2>&1
node api.mjs & LOOSE=1 PORT=8081 node api.mjs & trap 'kill %1 %2' EXIT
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

echo "== /history answers with the order itself, because of a mistake in the API"
sed '/^  url/s#}}$#}}/history#; /results.id/d' $get > orders/x.bru
run 'only status and code' _auth orders/x.bru --env-var baseUrl=http://localhost:8081
sed -i 's/^  res.body.code: eq 0/&\n  res.body.results[0].order: eq A-1\n  res.body.results[0].type: eq CREATED\n  res.body.results[1].type: eq PACKED/' orders/x.bru
run 'the events are checked too' _auth orders/x.bru --env-var baseUrl=http://localhost:8081
run 'the same, after the mistake is fixed' _auth orders/x.bru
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
if node coverage.mjs --strict > /dev/null; then r=green; else r=RED; fi; echo "   with --strict: $r"
