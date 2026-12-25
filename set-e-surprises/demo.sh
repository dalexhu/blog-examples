# Each case runs as its own script. "went on" means the line after the case was reached.
run() {
  printf '%-56s' "$2"
  out=$(bash -c "$1
$2
echo reached" 2>/dev/null); code=$?
  case $out in *reached) echo "went on, exit $code";; *) echo "stopped, exit $code";; esac
}
E='set -e'; P='set -euo pipefail'
printf '1\n2\n3\n' > /tmp/log; seq 1 200000 > /tmp/big

echo '== something failed, with set -e only'
run "$E" 'false'
run "$E" 'false | gzip > /tmp/x.gz'

echo '== something failed, with set -euo pipefail'
run "$P" 'false | gzip > /tmp/x.gz'
run "$P" 'v=$(false)'
run "$P" 'f() { local v=$(false); }; f'
run "$P" 'f() { local v; v=$(false); }; f'
run "$P" 'export v=$(false)'
run "$P" 'v=$(false; echo partial)'
run "$P" 'shopt -s inherit_errexit; v=$(false; echo partial)'
run "$P" 'echo "size: $(false)"'
run "$P" 'while read -r x; do :; done < <(false)'
run "$P" 'false & wait'
run "$P" 'false & wait $!'
run "$P" 'false && true'

echo '== a function that fails in the middle'
F='f() { false; echo "  still running"; }'
for call in 'f' 'if f; then :; fi' 'f || echo failed' 'f && echo fine'; do
  printf '%-56s' "$call"
  out=$(bash -c "$P; $F; $call" 2>&1)
  echo ${out:-stopped}
done

echo '== nothing went wrong, with set -euo pipefail'
run "$P" 'n=$(grep -c ERROR /tmp/log)'
run "$P" 'n=$(grep -c ERROR /tmp/log || true)'
run "$P" 'first=$(cat /tmp/log | head -1)'
run "$P" 'first=$(cat /tmp/big | head -1)'
run "$P" 'first=$(head -1 /tmp/big)'
run "$P" 'i=0; ((i++))'
run "$P" 'i=0; i=$((i + 1))'
run "$P" 'diff /tmp/log /tmp/big > /tmp/d'
run "$P" '[ -f /tmp/nope ] && echo found'
run "$P" 'f() { [ -f /tmp/nope ] && echo found; }; f'

echo '== a search that cannot read its file'
run "$P" 'n=$(grep -c ERROR /tmp/nope || true)'
run "$P" 'n=$(grep -c ERROR /tmp/nope) || [ $? = 1 ]'
run "$P" 'n=$(grep -c ERROR /tmp/log) || [ $? = 1 ]'
