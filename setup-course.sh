#!/usr/bin/env bash
# Set up the Coursera course environment (CARLA 0.8.4, Python 3.6) for the "course" user.
# Runs as root. Safe to run again; once the simulator is installed the link is not needed.
# Usage: ./setup-course.sh ['<download link of CarlaUE4Ubuntu.tar.gz from the course page>']
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
if [ $# -gt 1 ]; then
  echo "usage: ./setup-course.sh ['<download link>']   (put the link in single quotes)" >&2
  exit 2
fi
COURSE_URL=${1:-}
WS=/workspace
VENV=        # the course user has no CARLA 0.9.15 venv
CARLA_DIR=
ENV_USER=course

if [ "$(uname -sm)" != "Linux x86_64" ] || [ "$(id -u)" -ne 0 ]; then
  echo "Run this as root on the x86_64 Linux box." >&2
  exit 1
fi

STEPS=(system user tools nvim shell desktop course_python course_carla course_check)
. "$ROOT/steps/lib.sh"
for f in "$ROOT"/steps/*.sh; do . "$f"; done

check_repo_readable
mkdir -p "$WS"
run_steps "${STEPS[@]}"
log "done. Log in with: su - course"
