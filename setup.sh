#!/usr/bin/env bash
# Set up a vast.ai box for CARLA 0.9.15. Safe to run again.
# Runs as root; the environment is set up for the "carla" user.
# Usage: ./setup.sh [--maps]
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
WS=/workspace
VENV=$WS/venv
CARLA_DIR=$WS/carla
ENV_USER=carla
MAPS=0
for arg in "$@"; do
  case $arg in
    --maps) MAPS=1 ;;
    *) echo "usage: ./setup.sh [--maps]" >&2; exit 2 ;;
  esac
done

if [ "$(uname -sm)" != "Linux x86_64" ] || [ "$(id -u)" -ne 0 ]; then
  echo "Run this as root on the x86_64 Linux box." >&2
  exit 1
fi

STEPS=(system user python carla tools nvim shell desktop check)
. "$ROOT/steps/lib.sh"
for s in "${STEPS[@]}"; do . "$ROOT/steps/$s.sh"; done

check_repo_readable
mkdir -p "$WS"
run_steps "${STEPS[@]}"
log "done"
