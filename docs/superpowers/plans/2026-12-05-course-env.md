# Course Environment Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `setup-course.sh URL` builds a `course` user with the Coursera CARLA 0.8.4 + Python 3.6 environment, beside the unchanged `setup.sh` → `carla` user, both with the repo's zsh/nvim/tmux/btop/atuin setup and both safe to rerun.

**Architecture:** The target user becomes a variable (`ENV_USER`/`ENV_HOME`) in `steps/lib.sh`; each top-level script sets it and picks its step list. Shared root steps (system, tools, desktop) are reused; per-user steps (user, shell, nvim) run as `ENV_USER`; course-only steps live in `steps/course.sh`.

**Tech Stack:** bash, zsh config, micromamba (conda-forge python=3.6), curl, tar, UE4 4.18 binary.

**Spec:** `docs/superpowers/specs/2026-12-05-course-env-design.md`

## Global Constraints

- Scripts run as root on `Linux x86_64`; CARLA never runs as root.
- `course` paths: simulator `~/opt/CarlaSimulator`, marker `~/opt/CarlaSimulator/.installed`, Python env `~/opt/py36`, micromamba `~/.local/bin/micromamba`.
- Python 3.6 from conda-forge (`python=3.6 pip`); requirements installed with `python3 -m pip install -r ~/opt/CarlaSimulator/requirements.txt --user`.
- Disk needed for the course download+extract: 10 GB.
- The download URL is never printed or logged in full; log only its host.
- Expired/wrong link (HTTP 403/404) message contains: `link expired or wrong, copy a fresh one from the course page`.
- Every step is idempotent: a second run downloads nothing, writes no `.bak`, adds no duplicate lines, and never touches the other user's home.
- `carla`'s `python`/`python3` must not change.

## Review Focus

1. URL with `&`, `~`, `?`, `=` (real Coursera links) passed in single quotes → reaches curl intact, never shows in output. (Task 3 test)
2. Box that already ran the old `setup.sh`: `/usr/local/bin/{cargo,rustc,rustup}` are symlinks into `/home/carla` → setup replaces them, `course` gets its own cargo. (Task 2 test)
3. `course` already exists with bash as login shell (like `carla` on today's box) → switched to zsh, nothing else of theirs removed. (covered by existing `step_user`, checked on box in Task 6)
4. Port 2000 already taken (carla's server running) when the course check runs → check reports "port 2000 busy, skipped" instead of hanging or killing carla's server. (Task 4 test)
5. Download killed half way / extraction interrupted → next run resumes or redoes it without a new link if the `.part` is complete. (Task 3 test)

---

### Task 0: Baseline

- [ ] **Step 1:** `bash tests/local.sh` → `failures: 0` on the current uncommitted work (carla-user move, step timing, README).
- [ ] **Step 2:** Commit that work as it is (`feat: environment belongs to a carla user`), leaving out the py36 alias line in `config/zsh/aliases.zsh` (Task 2 removes it) and the two new docs, which go in Task 5's commit.

### Task 1: Target user as a variable

**Files:**
- Modify: `steps/lib.sh` (CARLA_USER/CARLA_HOME, `own_by_carla`, `as_carla`)
- Modify: `steps/user.sh`, `steps/python.sh`, `steps/carla.sh`, `steps/nvim.sh`, `steps/shell.sh`, `steps/check.sh`, `setup.sh`
- Test: `tests/local.sh` (the `as_carla` block)

**Interfaces:**
- Produces: `ENV_USER` (default `carla`), `ENV_HOME` (default `/home/$ENV_USER`); `as_user FUNCTION [ARGS]` (same contract as today's `as_carla`, also exports `ENV_USER`, `ENV_HOME`, `COURSE_URL` into the child); `own_by DIR`. `setup.sh` sets `ENV_USER=carla` before sourcing steps. `as_carla`/`own_by_carla`/`CARLA_USER`/`CARLA_HOME` are removed; every caller uses the new names. The sudoers file becomes `/etc/sudoers.d/90-$ENV_USER`.

- [ ] **Step 1:** In `tests/local.sh` rename the as_carla tests to `as_user`, driven by `ENV_USER=someone ENV_HOME=$T/ch`: asserts runuser got `someone`, `printenv HOME` = `$T/ch`, `printenv ENV_USER` = `someone`, step functions callable, failure passes through. Add `check "no carla-specific helper left" bash -c '! grep -rnE "as_carla|own_by_carla|CARLA_USER|CARLA_HOME" steps setup.sh'`.
- [ ] **Step 2:** Run `bash tests/local.sh` → the new checks FAIL.
- [ ] **Step 3:** Implement in `steps/lib.sh`, update all callers, add `ENV_USER=carla` in `setup.sh`.
- [ ] **Step 4:** `bash tests/local.sh` → `failures: 0`.
- [ ] **Step 5:** Commit `refactor: target user is ENV_USER, not hard-coded carla`.

### Task 2: Shared zsh config with per-user Python, per-user Rust, btop

**Files:**
- Modify: `config/zsh/exports.zsh`, `config/zsh/evals.zsh`, `config/zsh/aliases.zsh` (remove the py36 alias), `steps/nvim.sh` (`install_nvim_tools`, `install_rust`), `steps/shell.sh` (`install_zsh_config` venv link), `steps/tools.sh` (btop), `tests/check.sh` (btop in tool list)
- Test: `tests/local.sh`

**Interfaces:**
- Consumes: `as_user`, `ENV_HOME` (Task 1).
- Produces: zsh puts `~/opt/py36/bin` first on PATH iff `~/opt/py36/bin/python` exists; activates `~/.venv/base/.venv` iff its `bin/activate` exists. `install_zsh_config` makes the `~/.venv/base/.venv` link only when `VENV` is non-empty (`setup-course.sh` leaves `VENV` empty).

- [ ] **Step 1: Tests** in `tests/local.sh`:
  - `pypath HOME_DIR` = `HOME=$1 zsh -f -c 'source config/zsh/exports.zsh; print -r -- ${path[1]}'`. With `$T/p1/opt/py36/bin/python` present (executable stub): first PATH entry is `$T/p1/opt/py36/bin`. With no py36: first entry is not `*/opt/py36/bin`.
  - `HOME=$T/p1 zsh -f -c 'eval() { :; }; source config/zsh/evals.zsh'` exits 0 and prints nothing to stderr when `~/.venv/base/.venv` is missing.
  - `! grep -q py36 config/zsh/aliases.zsh`.
  - rust: with `ln -s /nonexistent/.cargo/bin/cargo $T/bin/cargo` as a stale link and `fix_rust_links $T/bin` run, `$T/bin/cargo` no longer exists (see Step 3).
  - shell: `install_zsh_config` with `VENV=` and HOME=`$T/zc` (zap clone stubbed via existing `.git` dir) creates no `$T/zc/.venv/base/.venv`.
- [ ] **Step 2:** Run → FAIL.
- [ ] **Step 3: Implement.** `exports.zsh`: `[[ -x ~/opt/py36/bin/python ]] && path=(~/opt/py36/bin $path)`. `evals.zsh`: guard the `source` with `[[ -f ... ]] &&`. `install_rust` stays per user (as `ENV_USER`), cargo reached through `$HOME/.cargo/bin` already in `exports.zsh`. Replace the `/usr/local/bin` cargo/rustc/rustup symlinks with `fix_rust_links DIR` (default `/usr/local/bin`): delete those three names in DIR if they are symlinks; called from `install_nvim_tools`. `tests/check.sh`'s `nvim needs cargo` check uses `PATH=$PATH:$HOME/.cargo/bin`. `step_tools`: `apt_ensure eza zoxide trash-cli btop`; `tests/check.sh` adds `"btop --version"` to the tool loop.
- [ ] **Step 4:** `bash tests/local.sh` → `failures: 0`.
- [ ] **Step 5:** Commit `feat: shared zsh config picks each user's Python; per-user rust; btop`.

### Task 3: Course steps (Python 3.6, simulator download)

**Files:**
- Create: `steps/course.sh`
- Test: `tests/local.sh` (new `# --- course` block, curl/df stubbed like the carla block)

**Interfaces:**
- Consumes: `log`, `as_user`, `own_by`, `free_gb`, `file_size`, `remote_size` (move these three from `steps/carla.sh` to `steps/lib.sh`), `COURSE_URL`.
- Produces: `step_course_python`, `step_course_carla` (root wrappers that `as_user` the functions below); `course_python_env` (micromamba + `~/opt/py36`, skip if `~/opt/py36/bin/python` reports 3.6); `course_files` (download/verify/extract, needs `COURSE_URL` only if no marker); `course_requirements`; `url_host URL` → prints host only; `course_archive_ok ARCHIVE` → 0 iff every `tar -tzf` entry starts with `CarlaSimulator/` and none contain `..` or start with `/`.
- Download target `~/opt/CarlaUE4Ubuntu.tar.gz` via `.part` + resume, same pattern as `download()` in `steps/carla.sh` (reuse it, moved to lib). curl output must not include the URL: run with `-sS` and replace any curl error text with the host-only message.

- [ ] **Step 1: Tests** (`HOME=$T/course`, curl stub returning the fake tarball, or `exit 22` with `STUB_HTTP=403`):
  - No marker, `COURSE_URL=` → non-zero, output contains `link`.
  - `STUB_HTTP=403` → non-zero, output contains `link expired or wrong, copy a fresh one from the course page`, no marker.
  - URL `'https://d.example.net/a.tar.gz?Expires=1&Signature=SECRET~x&Key-Pair-Id=K'` → success, curl log received exactly that URL, combined stdout/stderr does not contain `SECRET`, contains `d.example.net`.
  - Fake tarball must be `CarlaSimulator/CarlaUE4.sh` + `CarlaSimulator/requirements.txt`; after run: `~/opt/CarlaSimulator/.installed` exists, archive and `.part` gone.
  - Second run with `COURSE_URL=` → exit 0, curl log empty.
  - Tarball containing `../evil` → non-zero, `$T/evil` absent, no marker.
  - Low disk (`STUB_FREE_GB=5`) → non-zero, says `10 GB`, curl log empty.
  - Complete `.part` present, no marker → installed without a `-C -` request.
  - `url_host 'https://a.b.c/x?y=z'` = `a.b.c`.
- [ ] **Step 2:** Run → FAIL.
- [ ] **Step 3:** Implement `steps/course.sh` and the lib moves. micromamba fetched from `https://micro.mamba.pm/api/micromamba/linux-64/latest` (`tar -xj bin/micromamba`), env created with `-c conda-forge python=3.6 pip -y -q -p ~/opt/py36`. `course_requirements` runs the Global Constraints pip command with `~/opt/py36/bin/python3`, skipped when a marker file `~/opt/py36/.requirements-<sha256 of requirements.txt>` exists.
- [ ] **Step 4:** `bash tests/local.sh` → `failures: 0`.
- [ ] **Step 5:** Commit `feat: course steps: python 3.6 and the course simulator`.

### Task 4: `setup-course.sh` and its check

**Files:**
- Create: `setup-course.sh`, `tests/check-course.sh`
- Modify: `steps/check.sh` (add `step_course_check`), `tests/local.sh`

**Interfaces:**
- Consumes: everything above.
- Produces: `./setup-course.sh [URL]` — root + x86_64 guard like `setup.sh`; `ENV_USER=course`, `VENV=`, `WS=/workspace`, `COURSE_URL=${1:-}`; `STEPS=(system user tools nvim shell desktop course_python course_carla course_check)`. More than one argument → usage message, exit 2.
- `tests/check-course.sh` (run as course): `python3` and `python` are 3.6.x; `pip --version` says `python 3.6`; imports `numpy scipy matplotlib pygame PIL google.protobuf future`; tool loop same as `tests/check.sh`; nvim checks same; smoke test: if port 2000 is free, start `DISPLAY= SDL_VIDEODRIVER=offscreen ./CarlaUE4.sh -carla-server -benchmark -fps=20 -ResX=320 -ResY=240` in the background, wait ≤80 s for port 2000, run `timeout 60 python3 PythonClient/client_example.py -a -i` with `-f 30` frames (pass `--frames` if the script supports it, else kill after first `Vehicle at` line), require a `Vehicle at` line, kill only the server it started. Port busy → print `skip: port 2000 busy` (not a failure).
- Move the shared tool + nvim checks out of `tests/check.sh` into `tests/check-common.sh`, sourced by both check scripts.

- [ ] **Step 1: Tests** in `tests/local.sh`: syntax of the new files; `grep -q "STEPS=(system user tools nvim shell desktop course_python course_carla course_check)" setup-course.sh`; `grep -q "ENV_USER=course" setup-course.sh`; `setup-course.sh a b` (with uname/id stubbed to pass the guard) exits 2; check-course smoke test with `ss` stub reporting port 2000 busy prints `skip: port 2000 busy` and does not start `CarlaUE4.sh` (stub that touches a file).
- [ ] **Step 2:** Run → FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `bash tests/local.sh` → `failures: 0`.
- [ ] **Step 5:** Commit `feat: setup-course.sh for the Coursera environment`.

### Task 5: Vulkan for windowed runs, docs, drop provisioning

**Files:**
- Modify: `steps/course.sh` (`course_vulkan_default`), `README.md`, `DESIGN.md`, `docs/superpowers/specs/2026-12-05-vast-template-design.md` (status line), `tests/local.sh` (drop `provision.sh` from the syntax loop)
- Delete: `provision.sh`

**Interfaces:**
- Produces: `course_vulkan_default` (as course, called at the end of `course_files`).

- [ ] **Step 1: Find the setting on the box** (as course, `carla-view` running): write `~/opt/CarlaSimulator/CarlaUE4/Saved/Config/LinuxNoEditor/Engine.ini` with
  ```
  [/Script/LinuxTargetPlatform.LinuxTargetSettings]
  -TargetedRHIs=GLSL_430
  +TargetedRHIs=SF_VULKAN_SM5
  ```
  run `DISPLAY=:1 timeout 40 ./CarlaUE4.sh -windowed -carla-no-networking` and look for `LogInit: Using SDL_WINDOW_VULKAN` in `CarlaUE4/Saved/Logs/CarlaUE4.log`. If that fails, try the same key in `CarlaUE4/Config/DefaultEngine.ini`. Record what worked in `DESIGN.md`.
- [ ] **Step 2:** If one works: `course_vulkan_default` writes that file with `install_config` from `config/course/Engine.ini` (new file). If none works: `course_vulkan_default` adds a `.zlogin` hint line `echo "Windowed CARLA on this box: add -vulkan"` via `install_config` from `config/course/zlogin` (installed only for course). Local test: running it twice leaves one file and no `.bak`.
- [ ] **Step 3:** README: replace the provisioning section with "Course environment" (blank template → `git clone` → `./setup-course.sh '<link>'`, where to copy the link, `su - course`, one CARLA server at a time, rerun needs no link, `atuin login` per user). DESIGN.md: the two-user layout. Template spec: first line `Status: superseded by 2026-12-05-course-env-design.md`. Delete `provision.sh`.
- [ ] **Step 4:** `bash tests/local.sh` → `failures: 0`.
- [ ] **Step 5:** Commit `feat: vulkan default for course windowed runs; docs; drop provisioning`.

### Task 6: On the box

- [ ] **Step 1:** Copy the branch to the box: `rsync -a --delete --exclude .git ~/vast-setup/ box:/root/vast-setup/` (`ClearAllForwardings=yes`).
- [ ] **Step 2:** `./setup-course.sh '<link>'` (link from this session, valid until 2026-12-06 18:06 +07; else ask the user for a fresh one). Expect `failures: 0` in course_check.
- [ ] **Step 3:** Run `./setup-course.sh` again with no link → no download, no `.bak` (`find /home/course -name '*.bak' -newer /root/vast-setup/setup-course.sh` empty), check passes.
- [ ] **Step 4:** `./setup.sh` → `failures: 0`; then `./setup-course.sh` again → still passes (order independence). `carla`: `zsh -ic 'python --version'` = 3.10.x; `course`: 3.6.15.
- [ ] **Step 5:** Clean up today's manual work: remove the py36 alias block from `/home/carla/.bashrc`; `rm -rf /home/carla/opt /home/carla/.local/bin/micromamba`.
- [ ] **Step 6:** Report; commit only fixes found here. Pushing waits for the user.
