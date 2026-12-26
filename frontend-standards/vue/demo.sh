#!/bin/bash
# Runs inside the container. Every step states what it expects and stops when that is not what happened.
set -uo pipefail
row() { printf '  %-56s%s\n' "$1" "$2"; }
fail() { echo "NOT AS EXPECTED: $1"; cat /tmp/out 2>/dev/null; exit 1; } >&2
passes() { "${@:2}" >/tmp/out 2>&1 || fail "$1"; row "$1" passes; }
stops() { # text, what the output must contain, command
  "${@:3}" >/tmp/out 2>&1 && fail "$1 (it passed)"; grep -qE "$2" /tmp/out || fail "$1 (another error)"; row "$1" "stops: $(grep -oE "$2" /tmp/out | head -1)"; }
page() { # what the HTML must contain
  node render.mjs >/tmp/out 2>/tmp/warn || fail 'render the page'; grep -qF "$1" /tmp/out || fail "the page has no $1"; row 'the page' "$(cat /tmp/out)"; }
clean() { git reset -q --hard start && git clean -fdq src; }
order=src/features/orders/OrderPage.vue
git init -q && git add . && git commit -qm start && git tag start
passes 'the project as it is, npm run check' npm run -s check
page '<p>Ann</p>'

echo '== the checks of the first project, on a .vue file'
cp vue-shim.d.ts.txt src/shim.d.ts
sed -i 's/^const buyer/debugger\nconst buyer/; s/label="Pay"/:label="12"/' $order
passes 'eslint without the Vue plugin, a debugger in it' npx eslint src -c eslint.ts-only.js
passes 'tsc, a number passed to a text prop' npx tsc
stops 'eslint with the Vue plugin' "Unexpected 'debugger' statement" npm run -s lint
stops 'vue-tsc' "Type 'number' is not assignable to type 'string'" npm run -s types
clean

echo '== a component name with a typing mistake, <UserCrad>'
sed -i "s/<UserCard /<UserCrad /; s/import { UserCard, type User }/import type { User }/" $order
passes 'vue-tsc' npm run -s types
stops 'eslint, vue/no-undef-components' "'<UserCrad>' component has been used, but not defined" npm run -s lint
node render.mjs >/tmp/out 2>&1; grep -q 'Failed to resolve component: UserCrad' /tmp/out || fail 'no warning from Vue'
grep '^<section>' /tmp/out | grep -q '<p>Ann</p>' && fail 'the card is on the page'
row 'the page' "$(grep '^<section>' /tmp/out)"
clean

echo '== a component changes its own prop'
sed -i "s#<p>#<p @click=\"user.name = 'Bob'\">#" src/features/users/UserCard.vue
stops 'eslint, vue/no-mutating-props' 'Unexpected mutation of "user" prop' npm run -s lint
clean

echo '== orders reaches into the folder of users, three ways'
reach() { sed -i "s#import { UserCard, type User } from '@/features/users'#import type { User } from '@/features/users'\n$1#" $order; }
first() { npx eslint src -c eslint.first-try.js; }
no='Import a feature through its index.ts'
reach "import UserCard from '@/features/users/UserCard.vue'"
stops "'@/features/users/UserCard.vue', first rule" 'import is restricted' first
stops '                                the full rule' "$no" npm run -s lint; clean
reach "import UserCard from '../users/UserCard.vue'"
passes "'../users/UserCard.vue', first rule" first
stops '                         the full rule' "$no" npm run -s lint; clean
reach "import { defineAsyncComponent } from 'vue'\nconst UserCard = defineAsyncComponent(() => import('@/features/users/UserCard.vue'))"
passes "import('@/features/users/UserCard.vue'), first rule" first
stops '                                        the full rule' "$no" npm run -s lint; clean
sed -i "s#^defineProps#import type { User } from '@/features/users'\nexport type Owner = User\ndefineProps#" src/shared/BaseButton.vue
stops 'shared/ uses a feature' 'shared/ must not use a feature' npm run -s lint
clean

echo '== the file is UserCard.vue, the import says ./Usercard.vue'
sed -i 's#./UserCard.vue#./Usercard.vue#' src/features/users/index.ts
stops 'vue-tsc' "Cannot find module './Usercard.vue'" npm run -s types
cp vue-shim.d.ts.txt src/shim.d.ts
passes "vue-tsc, with a declare module '*.vue' in the project" npm run -s types
stops 'the page' 'Failed to load url ./Usercard.vue' node render.mjs
