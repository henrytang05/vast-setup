#!/usr/bin/env bash
# Run by vast.ai at boot through the template's PROVISIONING_SCRIPT variable.
# Gets this repo into /workspace/vast-setup and runs setup.sh.
# Extra setup.sh options go in the VAST_SETUP_ARGS variable (e.g. --maps).
# Progress: tail -f /var/log/portal/provisioning.log
set -euo pipefail
REPO=https://github.com/henrytang05/vast-setup
DIR=/workspace/vast-setup

if [ -d "$DIR/.git" ]; then
  git -C "$DIR" pull --ff-only || echo "git pull failed; using the copy already there"
else
  git clone "$REPO" "$DIR"
  # Pull over HTTPS without a login; push over SSH with the forwarded key.
  git -C "$DIR" remote set-url --push origin git@github.com:henrytang05/vast-setup.git
fi

cd "$DIR"
# shellcheck disable=SC2086  # VAST_SETUP_ARGS is a list of options
exec ./setup.sh ${VAST_SETUP_ARGS:-}
