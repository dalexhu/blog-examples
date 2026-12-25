#!/bin/bash
# Runs inside the Playwright container: one change at a time, and which tests notice.
set -eu
cp -r /src /w; cd /w
npm install --silent --no-audit --no-fund --no-save @playwright/test@1.66.1 > /dev/null 2>&1

pid=
serve() { # settings for the server
  if [ -n "$pid" ]; then kill "$pid"; wait "$pid" 2> /dev/null || true; fi
  env "$@" node server.mjs & pid=$!
  sleep 0.7
}
trap 'kill "$pid"' EXIT
pw() { if npx playwright test "$@" > /tmp/log 2>&1; then echo green; else echo RED; fi; }
back() { cp /src/page.html .; }
round() { printf '   %-46s mock: %-6s real backend: %s\n' "$1" "$(pw --project=mock)" "$(pw --project=live)"; back; }
lesson() { printf '   %-46s %s\n' "$1" "$(pw --project=lessons -g "$1")"; }

echo "== one mistake at a time"
serve SLOW=50;   round 'no mistake'
serve RENAMED=1; round 'the backend renames total to amount'
serve SLOW=50
sed -i "s/if (!response.ok) {.*return }/if (!response.ok) return/" page.html
round 'no message when loading fails'
sed -i "s#/cancel#/cancle#" page.html
round 'the Cancel button calls a wrong address'

echo "== A-2 is on the page, the test says it is gone"
lesson 'gone, checked at once'
lesson 'gone, checked after the list is there'

echo "== a request the test forgot"
lesson 'forgotten request, no guard'
lesson 'forgotten request, with a guard'
lesson 'only asks for the page'
lesson 'same address, another method'

echo "== the list takes 1.5 seconds"
serve SLOW=1500
lesson 'waiting half a second'
lesson 'waiting for the row'
serve SLOW=50

echo "== a redesign renames the CSS class"
sed -i 's/btn-cancel/button-plain/' page.html
lesson 'found by class'
lesson 'found by role and name'
back
echo "== the button becomes an icon without a name"
sed -i "s#button.textContent = 'Cancel'#button.innerHTML = '<svg width=16 height=16></svg>'#" page.html
lesson 'found by class'
lesson 'found by role and name'
back

echo "== a test that fails the first time and passes the second"
printf '   %-46s %s\n' '--retries=1' "$(pw --project=lessons -g 'fails the first time' --retries=1)"
printf '   %-46s %s\n' '--retries=1 --fail-on-flaky-tests' "$(pw --project=lessons -g 'fails the first time' --retries=1 --fail-on-flaky-tests)"

left() { node -e "fetch('http://localhost:8080/api/orders').then(r => r.json()).then(l => console.log('   still there: ' + (l.map(o => o.id).filter(i => i.startsWith('E2E')).join() || 'nothing')))"; }
echo "== the test with the real backend stops before it clicks Cancel"
sed "s/^  await row.getByRole/  expect('something').toBe('wrong')\n&/" tests/orders.live.spec.ts > tests/stops.live.spec.ts
printf '   %-46s %s\n' 'cancels an order' "$(pw --project=live stops)"; left
echo "== two failing tests, and what they leave behind"
lesson 'cleans up on its last line'
lesson 'cleans up in afterEach'
left
