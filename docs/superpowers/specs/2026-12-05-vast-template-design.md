Status: superseded by 2026-12-05-course-env-design.md (no setup at boot; plain template, clone and run).

# vast.ai template that sets up the box by itself

## Why

Starting a box today means: pick the NVIDIA CUDA template, wait for boot, install
and log in to `gh`, clone this repo, run `./setup.sh`. The goal is to pick one
saved template and have all of that happen without you.

## Goals / non-goals

- Goal: launch the template, come back ~10 min later, `ssh box`, everything installed.
- Goal: setup progress and failures visible from the box.
- Non-goal: updating `~/.ssh/config` with the new IP/port (still by hand; a Mac
  `box-up` command can come later).
- Non-goal: a pre-built Docker image (too big to pull, needs rebuilding).
- Anti-goal: breaking vast's own boot (SSH, portal, Jupyter) by replacing it.

## Approaches

1. **Template whose boot runs the setup** (picked). No upkeep, uses vast's own hooks.
2. Option 1 + a Mac `box-up` command that rents the box and rewrites the SSH
   config. Deferred: offer selection is fiddly; can be added on top later.
3. Custom Docker image with everything baked in. Rejected: 20+ GB pull per new
   host and a rebuild for every change.

## Design

- Found on the box: the template's on-start command is vast's `entrypoint.sh`;
  replacing it would skip vast's boot. The base image instead runs the URL in the
  `PROVISIONING_SCRIPT` env var at boot, logs to
  `/var/log/portal/provisioning.log`, shows a red "provisioning not yet complete"
  notice at login while it runs, and writes `/.provisioning_complete` on success.
  A failed run is tried again on the next start.
- New `provision.sh` in this repo (public now, so no GitHub login needed): clone
  `https://github.com/henrytang05/vast-setup` to `/workspace/vast-setup` (or
  `git pull --ff-only` if present), then run `./setup.sh`. Non-zero exit if setup fails.
- New template "CARLA box", made with `vastai create template` from the Mac:
  same image, ports, env and disk (100 GB) as the NVIDIA CUDA template in use now
  (`vastai/base-image:cuda-13.2.1-auto`), on-start left as `entrypoint.sh`, plus
  `PROVISIONING_SCRIPT=https://raw.githubusercontent.com/henrytang05/vast-setup/main/provision.sh`.
  Private to your account.
- README "Set up a box": launch the template, update `HostName`/`Port`,
  `ssh box`, follow progress with `tail -f /var/log/portal/provisioning.log`.
  Includes today's uncommitted README edits.

## Left to the builder

- Exact copy of the current template's env/ports (read with the vastai CLI).
- Testing: `bash tests/local.sh` for `provision.sh` with git stubbed; one real
  launch of the template to confirm, then destroy that instance.
