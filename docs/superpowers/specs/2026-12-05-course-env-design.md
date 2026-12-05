# Course environment (Coursera CARLA 0.8.4) next to the current one

## Why

The Coursera self-driving course ships its own modified CARLA 0.8.4 binary and a
setup guide (Ubuntu, Python 3.5/3.6, `$HOME/opt/CarlaSimulator`, `python3`
everywhere). The current vast-setup builds a different world (CARLA 0.9.15,
Python 3.10 venv, zsh). The goal is a second environment that matches what the
course teaches, so guide commands can be copied as written, without disturbing
the current one.

## How it is used

1. Rent a box from a blank vast template (no provisioning script).
2. `ssh` in as root, `git clone` vast-setup.
3. Run one or both, in any order:
   - `./setup.sh` — current env, user `carla` (unchanged).
   - `./setup-course.sh '<fresh Coursera download link>'` — course env, user `course`.
4. `su - course` (or ssh as `course`) and follow the guide.

## Goals / non-goals / anti-goals

- Goal: `course` user where the guide's commands work as written: `python3`,
  `python`, `pip`, `pip3` are Python 3.6; simulator in `~/opt/CarlaSimulator`.
- Goal: both users get the same personal setup from this repo: zsh (Zap,
  starship), nvim (config + pinned plugins), tmux, btop, atuin.
- Goal: the two environments are independent: either script works on a blank
  box, and running one never changes the other user's setup.
- Goal: safe to run again. Each script can be run any number of times, and the
  two in any order, on the same box: a rerun only does what is missing, never
  breaks a working setup, and never touches the other user's files. A rerun with
  the simulator already installed needs no link. An interrupted run (killed
  download, half extraction) is finished by the next run.
- Non-goal: setup at boot (`provision.sh` and the vast-template design are dropped).
- Non-goal: storing the course archive anywhere (no GitHub release, no private
  copy). It is downloaded from the link given on each run.
- Non-goal: pinning Python packages to 2019 versions. Install exactly what the
  guide says (`requirements.txt`, minimum versions).
- Anti-goal: anything that makes `carla`'s `python` or `python3` change.
- Anti-goal: the course archive or link ending up in the public repo or its logs.

## Constraints (found on the current box)

- Coursera links are signed and expire about a day after you copy them; an expired
  one returns HTTP 403.
- uv has no Python older than 3.8. conda-forge still has 3.6.15 with its own
  OpenSSL 1.1, so pip works on Ubuntu 24.04. micromamba (single binary) installs it.
- CARLA (UE4) refuses to run as root.
- On the VNC desktop, OpenGL is Mesa llvmpipe (software). UE 4.18 crashes on the
  first frame (`IsRHIDeviceIntel()` assert). `-vulkan` uses the RTX GPU and works.
  Headless (`DISPLAY= SDL_VIDEODRIVER=offscreen ... -carla-server`) works as is.
- One GPU, one desktop (`:1`), one port 2000: only one CARLA server at a time.

## Approaches

1. **Two scripts sharing the step helpers** (picked). `setup-course.sh` reuses
   `steps/lib.sh` and the desktop step; each script stays small and testable.
2. One `setup.sh` with a mode argument. Rejected: a branch per difference, and a
   change for one env can break the other.
3. Separate repo. Rejected: duplicates the desktop and helper code.

## Design

`setup-course.sh URL` (root, x86_64 Linux) runs steps:
`system user tools nvim shell desktop course_python course_carla course_check`,
with the per-user steps aimed at `course` instead of `carla`.

- **lib**: the target user becomes a variable (`ENV_USER`, `ENV_HOME`) that each
  script sets (`carla` / `course`); `as_user FN` and `own_by DIR` use it. The
  existing `as_carla`/`own_by_carla` callers move to the new names.
- **system, tools, desktop** (root, shared): the existing steps, plus `btop` (apt)
  in tools. Idempotent, so running both scripts is fine.
- **user**: the existing step for the target user: zsh login shell, groups
  `video render sudo`, root's `authorized_keys` copied so `ssh course@box` works.
  `course` gets the same sudo as `carla` (my call: needed for apt while learning;
  the guide assumes a normal Ubuntu user with sudo).
- **shell, nvim**: the existing steps, run as the target user. Per-user parts
  that today point at carla move to the target user's home: Rust/cargo lives in
  each user's `~/.cargo` (on PATH through `exports.zsh`), not symlinked from
  carla's home into `/usr/local/bin` (`/home/carla` is not readable by others).
  The `~/.venv/base/.venv` link (to `/workspace/venv`) is made only for `carla`.
- **Shared zsh config, two Pythons**: `evals.zsh` activates
  `~/.venv/base/.venv` only if it exists (it doesn't for `course`).
  `exports.zsh` puts `~/opt/py36/bin` first on PATH if it exists (it doesn't for
  `carla`). Same config files, each user gets their own Python.
- **atuin**: kept as it is: installed system-wide by the tools step (release
  binary) and started by `evals.zsh`. You run `atuin login` yourself per user.
- **course_python** (as course): micromamba into `~/.local/bin`; env
  `~/opt/py36` = `python=3.6 pip` from conda-forge. PATH comes from the shared
  `exports.zsh` line above; `DISPLAY=:1` already comes from `zshenv`.
- **course_carla** (as course): skip if `~/opt/CarlaSimulator/.installed` exists.
  Otherwise the URL is required. Check disk (~10 GB), download resumably to
  `~/opt/CarlaUE4Ubuntu.tar.gz.part`, check that every entry is under
  `CarlaSimulator/` (no absolute or `..` paths), extract into `~/opt`, write the
  marker, delete the archive. Then
  `python3 -m pip install -r ~/opt/CarlaSimulator/requirements.txt --user`, as
  the guide says.
  - A 403 or 404 prints "link expired or wrong, copy a fresh one from the course page".
  - Never echo the full URL (it carries a signature); log only the host.
- **course_check** (as course): `python3 --version` is 3.6.x; the requirements
  import; headless smoke test: start the server offscreen, run
  `PythonClient/client_example.py -a` for a few frames, stop the server.
- **Vulkan**: make windowed runs use Vulkan by default so the guide's commands
  work as written (a UE4 config override under the simulator's config). If no
  config override works, print a one-line hint at `course` login instead:
  "add -vulkan to windowed runs".
- **Clean-up of today's manual work**: remove the `python` → py36 alias from
  `config/zsh/aliases.zsh` and from `carla`'s `.bashrc` on the current box; delete
  `/home/carla/opt` and carla's micromamba after `course` works.
- **Drop** `provision.sh`, its test lines, its README section, and mark the
  vast-template design as superseded.
- **README**: a "Course environment" section: how to get the link, run the
  script, log in, the guide differences (`-vulkan` if needed, one server at a time).
- **Tests** (`tests/local.sh`, curl stubbed): missing URL fails with a clear
  message; 403 gives the expired-link message; an archive with a path outside
  `CarlaSimulator/` is refused; rerun with the marker set needs no URL and does no
  download; `as_user` runs as `ENV_USER`; zsh config picks py36 only when it exists;
  running a script twice changes nothing the second time (no new backups, no
  duplicate lines, no re-download); a half-extracted simulator is redone.
- **check**: `tests/check.sh` gets the course variant (Python 3.6 + 0.8.4 smoke
  test instead of 3.10/torch/0.9.15); the tool and nvim checks run for both users.

## Left to the builder

- The exact UE4 config file and key for the Vulkan default (verify on the box).
- Whether the smoke test also tries a windowed `-vulkan` run.
- apt packages the 0.8.4 binary needs beyond `SYSTEM_PACKAGES` (it ran on a box that
  already had them; check on a blank one).
