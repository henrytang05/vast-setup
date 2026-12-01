#!/usr/bin/env bash
# Tests that run on any machine: bash tests/local.sh
cd "$(dirname "$0")/.." || exit 1
ROOT=$PWD
FAILS=0
check() { # check "name" cmd...
  local name=$1; shift
  if "$@" >/dev/null 2>&1; then echo "ok   $name"; else echo "FAIL $name"; FAILS=$((FAILS+1)); fi
}
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT

for f in setup.sh steps/*.sh bin/* tests/*.sh; do
  [ -e "$f" ] && check "syntax $f" bash -n "$f"
done

# --- lib
check "lib exists" test -f steps/lib.sh
lib() { ( set -euo pipefail; . "$ROOT/steps/lib.sh"; "$@" ); }

echo new > "$T/src"
check "install_config creates missing file" lib install_config "$T/src" "$T/a/dest"
check "install_config content" cmp "$T/src" "$T/a/dest"
lib install_config "$T/src" "$T/a/dest" >/dev/null 2>&1
check "identical file makes no backup" test ! -e "$T/a/dest.bak"
echo original > "$T/dest2"
lib install_config "$T/src" "$T/dest2" >/dev/null 2>&1
check "differing file is replaced" cmp "$T/src" "$T/dest2"
echo newer > "$T/src"
lib install_config "$T/src" "$T/dest2" >/dev/null 2>&1
check "backup keeps the first original" grep -qx original "$T/dest2.bak"

step_boom() { false; echo unreachable; }
out=$( ( set -euo pipefail; . steps/lib.sh; run_steps boom ) 2>&1 ); rc=$?
check "failing step exits non-zero" test "$rc" -ne 0
check "failing step is named" grep -q "FAILED in step: boom" <<<"$out"
check "failing step stops at the error" bash -c '! grep -q unreachable <<<"$1"' _ "$out"

check "no history, caches or backups tracked" bash -c '! git ls-files | grep -E "zsh_history|zcompdump|\.bak"'

echo "failures: $FAILS"
[ "$FAILS" -eq 0 ]
