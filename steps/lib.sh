# Shared helpers, sourced by setup.sh and the tests.

log() { printf '==> %s\n' "$*"; }
have() { command -v "$1" >/dev/null 2>&1; }

# Copy SRC to DEST. Identical: do nothing. Different: keep the first original as DEST.bak.
install_config() {
  local src=$1 dest=$2
  if [ -f "$dest" ]; then
    cmp -s "$src" "$dest" && return 0
    [ -e "$dest.bak" ] || cp -p "$dest" "$dest.bak"
  fi
  mkdir -p "$(dirname "$dest")"
  cp "$src" "$dest"
  log "installed $dest"
}

_report_failure() {
  local rc=$?
  if [ "$rc" -ne 0 ] && [ -n "${CURRENT_STEP:-}" ]; then
    echo "FAILED in step: $CURRENT_STEP" >&2
  fi
}

run_steps() {
  local s
  trap _report_failure EXIT
  for s in "$@"; do
    CURRENT_STEP=$s
    log "step: $s"
    "step_$s"
  done
  CURRENT_STEP=
}
