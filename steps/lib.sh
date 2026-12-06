# Shared helpers, sourced by setup.sh and the tests.

# Colors only on a terminal, and never when NO_COLOR is set.
if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
  C_RESET=$'\e[0m' C_BOLD=$'\e[1m' C_DIM=$'\e[2m' C_RED=$'\e[31m' C_GREEN=$'\e[32m'
  STEP_COLORS=($'\e[34m' $'\e[33m' $'\e[35m' $'\e[36m' $'\e[32m' $'\e[94m' $'\e[93m' $'\e[95m')
else
  C_RESET= C_BOLD= C_DIM= C_RED= C_GREEN=
  STEP_COLORS=('')
fi
STEP_COLOR=${STEP_COLOR:-}   # passed in when a step runs as ENV_USER

# The arrow takes the color of the step that is running, so each line shows its phase.
log() { printf '%s==>%s %s\n' "$STEP_COLOR" "$C_RESET" "$*"; }

# 75 -> 1m15s, 4 -> 4s
fmt_secs() {
  local s=$1
  if [ "$s" -ge 60 ]; then printf '%dm%02ds' $((s / 60)) $((s % 60)); else printf '%ds' "$s"; fi
}

# A full-width colored banner for the start of a step: "[3/8] carla".
step_header() {
  local n=$1 total=$2 name=$3 line
  line=$(printf '%*s' 50 '' | tr ' ' '-')
  printf '\n%s%s%s\n%s%s[%d/%d] %s%s\n%s%s%s\n' \
    "$STEP_COLOR" "$line" "$C_RESET" "$STEP_COLOR" "$C_BOLD" "$n" "$total" "$name" "$C_RESET" \
    "$STEP_COLOR" "$line" "$C_RESET"
}

# Time table of the steps that ran. Uses STEP_NAMES/STEP_SECS/STEP_START; a failed step is marked.
print_summary() {
  local failed=${1:-} i total=0 n=${#STEP_NAMES[@]} color status
  [ "$n" -gt 0 ] || return 0
  printf '\n%sSetup time%s\n' "$C_BOLD" "$C_RESET"
  printf '%s  %-10s %8s%s\n' "$C_DIM" step time "$C_RESET"
  for ((i = 0; i < n; i++)); do
    color=${STEP_COLORS[i % ${#STEP_COLORS[@]}]}
    status=
    if [ -n "$failed" ] && [ "$i" -eq $((n - 1)) ]; then status=" ${C_RED}FAILED${C_RESET}"; fi
    printf '  %s%-10s%s %8s%s\n' "$color" "${STEP_NAMES[i]}" "$C_RESET" "$(fmt_secs "${STEP_SECS[i]}")" "$status"
    total=$((total + STEP_SECS[i]))
  done
  printf '  %s%-10s %8s%s\n' "$C_BOLD" total "$(fmt_secs "$total")" "$C_RESET"
}
# Disk space and resumable downloads (CARLA 0.9.15 and the course simulator).
free_gb() { df -Pk "$1" | awk 'NR==2 {print int($4 / 1024 / 1024)}'; }
file_size() { if [ -f "$1" ]; then wc -c < "$1" | tr -d ' '; else echo 0; fi; }
remote_size() { curl -fsIL "$1" | tr -d '\r' | awk 'tolower($1)=="content-length:" {n=$2} END {print n}'; }

# Download resumably into DEST. A file at DEST is always complete.
download() {
  local url=$1 dest=$2 part=$2.part
  [ -f "$dest" ] && return 0
  # curl -C - fails on a file that is already complete, so check the size first.
  if [ ! -f "$part" ] || [ "$(file_size "$part")" != "$(remote_size "$url")" ]; then
    # Explicit return: callers use `download ... || ...`, where set -e is off.
    curl -fL --retry 5 --retry-delay 5 -C - -o "$part" "$url" || return
  fi
  mv "$part" "$dest"
}

have() { command -v "$1" >/dev/null 2>&1; }

# The environment (shell, editor, Python, CARLA) belongs to this user, not root.
# setup.sh sets carla, setup-course.sh sets course.
ENV_USER=${ENV_USER:-carla}
ENV_HOME=${ENV_HOME:-/home/$ENV_USER}

# Each user's Hugging Face cache. carla keeps the original folder; others get their own,
# so one setup never takes the other user's cache. config/zshenv matches this.
hf_home_dir() {
  if [ "$ENV_USER" = carla ]; then echo "$WS/.hf_home"; else echo "$WS/.hf_home-$ENV_USER"; fi
}

# Give DIR and everything in it to ENV_USER. Only touches files the user does not own yet,
# so a rerun over a big folder is quick.
own_by() { # DIR
  find "$1" ! -user "$ENV_USER" -exec chown -h "$ENV_USER:" {} +
}

# The steps run as ENV_USER and source the repo again, so that user must be able to
# read it. A clone in /root is not readable by others; check with "nobody" up front.
check_repo_readable() {
  if ! runuser -u nobody -- test -r "$ROOT/steps/lib.sh" 2>/dev/null; then
    echo "$ROOT can only be read by root, but setup runs steps as $ENV_USER." >&2
    echo "Clone the repo into /workspace instead: git clone https://github.com/henrytang05/vast-setup /workspace/vast-setup" >&2
    return 1
  fi
}

# Run a step function (or a command) as ENV_USER, with that user's HOME.
# The step files are sourced again in that shell, so their functions are there.
as_user() { # FUNCTION [ARGS]
  runuser -u "$ENV_USER" -- env \
    -u XDG_CONFIG_HOME -u XDG_DATA_HOME -u XDG_CACHE_HOME -u XDG_STATE_HOME \
    -u XDG_RUNTIME_DIR -u ZDOTDIR -u TMUX -u TMUX_PANE \
    -u UV_PYTHON_INSTALL_DIR -u UV_PYTHON_BIN_DIR -u UV_CACHE_DIR -u UV_TOOL_DIR -u UV_TOOL_BIN_DIR \
    -u UV_PROJECT_ENVIRONMENT -u UV_PYTHON -u UV_PYTHON_PREFERENCE \
    HOME="$ENV_HOME" USER="$ENV_USER" LOGNAME="$ENV_USER" SHELL="$(command -v zsh || echo /bin/bash)" \
    ENV_USER="$ENV_USER" ENV_HOME="$ENV_HOME" COURSE_URL="${COURSE_URL:-}" \
    ROOT="$ROOT" WS="${WS:-}" VENV="${VENV:-}" CARLA_DIR="${CARLA_DIR:-}" MAPS="${MAPS:-0}" \
    STEP_COLOR="$STEP_COLOR" \
    bash -c 'set -euo pipefail; cd "$HOME"
      . "$ROOT/steps/lib.sh"
      for f in "$ROOT"/steps/*.sh; do . "$f"; done
      "$@"' as_user "$@"
}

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
    STEP_COLOR=
    STEP_SECS[${#STEP_SECS[@]}]=$((SECONDS - STEP_START))
    print_summary failed >&2
    echo "${C_RED}FAILED in step: $CURRENT_STEP${C_RESET}" >&2
  fi
}

run_steps() {
  local s i=0
  STEP_NAMES=() STEP_SECS=()
  trap _report_failure EXIT
  for s in "$@"; do
    CURRENT_STEP=$s
    STEP_COLOR=${STEP_COLORS[i % ${#STEP_COLORS[@]}]}
    STEP_NAMES+=("$s")
    STEP_START=$SECONDS
    step_header $((i + 1)) $# "$s"
    "step_$s"
    STEP_SECS+=($((SECONDS - STEP_START)))
    i=$((i + 1))
  done
  CURRENT_STEP= STEP_COLOR=
  print_summary
}
