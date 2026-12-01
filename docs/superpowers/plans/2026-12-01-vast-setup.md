# vast-setup Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A private repo whose `./setup.sh` sets up a vast.ai box for CARLA 0.9.15 work with the user's zsh and tmux.

**Architecture:** `setup.sh` sources one file per concern from `steps/`, in order. Each step checks what is already there before acting. Runtime commands live in `bin/` and are linked into `/usr/local/bin`.

**Tech Stack:** Bash, apt, uv, TigerVNC, noVNC, ffmpeg (NVENC).

**Spec:** `DESIGN.md`

## Global Constraints
- Target: vast.ai base image, Ubuntu 24.04, x86_64, NVIDIA GPU, root login.
- Python 3.10 venv at `/workspace/venv`; `carla==0.9.15`; `numpy<2`; PyTorch from `https://download.pytorch.org/whl/cu128`.
- CARLA at `/workspace/carla`, from `https://carla-releases.s3.us-east-005.backblazeb2.com/Linux/CARLA_0.9.15.tar.gz` (8.4 GB). Maps, only with `--maps`: `AdditionalMaps_0.9.15.tar.gz` (7.4 GB), same folder.
- Safe to run any number of times. `set -euo pipefail`; a failure names the step.
- No keys, tokens or shell history in the repo.
- VNC and noVNC listen on `127.0.0.1` only (VNC 5901, noVNC 6080).
- Neovim: latest stable release tarball, no config.
- Do not install or upgrade NVIDIA drivers or CUDA apt packages (vast guide rule).
- Commit messages end with `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`.

## Review Focus
1. CARLA download or extraction interrupted: the rerun resumes and never treats a partial install as complete (Task 2).
2. `uv pip install` in zsh installs into `/workspace/venv`, although the Mac config sets `UV_PYTHON=3.12` (Task 3).
3. A config file on the box already differs: it is backed up once, then replaced; an identical file makes no backup (Task 3).
4. `carla-server` or `carla-view` run while already running: report it and exit 0, with no second copy (Tasks 2, 4).
5. Too little free disk before download: stop early with the space needed (Task 2).

## Files
```
setup.sh              options, step runner
steps/lib.sh          log, have, install_config
steps/{system,python,carla,tools,shell,desktop}.sh
bin/{carla-server,carla-view,carla-stream}
config/               .tmux.conf, tmux_fib.sh, starship.toml, zsh/
tests/local.sh        runs on the Mac
tests/check.sh        runs on the box
README.md, DESIGN.md, .gitignore
```

---

### Task 1: Runner, system packages, Python

**Files:** Create `setup.sh`, `steps/lib.sh`, `steps/system.sh`, `steps/python.sh`, `tests/local.sh`, `.gitignore`

**Interfaces (Produces):**
- `./setup.sh [--maps]`; each step file defines `step_<name>`.
- `log MSG`; `have CMD`; `install_config SRC DEST`: no-op if identical, else copy `DEST` to `DEST.bak` only if `DEST.bak` does not exist, then overwrite.
- Variables: `ROOT`, `WS=/workspace`, `VENV=$WS/venv`, `CARLA_DIR=$WS/carla`, `MAPS=0|1`.

- [ ] Write `tests/local.sh`: `bash -n` on every script; in a temp dir assert `install_config` creates a missing file, makes no `.bak` when identical, and keeps the first original in `.bak` after two differing installs; assert no tracked file matches `zsh_history|zcompdump|\.bak`.
- [ ] Run `bash tests/local.sh`; expect FAIL (files missing).
- [ ] Implement runner and lib. Failure message: `FAILED in step: <name>`.
- [ ] `step_system`: apt install only missing packages: CARLA libs (`libomp5 libvulkan1 vulkan-tools libsdl2-2.0-0 xdg-user-dirs libjpeg-turbo8 libtiff6`) and `git curl ca-certificates tmux zsh ffmpeg jq`. Check each name with `apt-cache policy` on the box.
- [ ] `step_python`: install uv if missing; `uv venv --python 3.10 $VENV` if missing; install torch and torchvision from the cu128 index, then `carla==0.9.15 'numpy<2' networkx shapely pygame opencv-python pillow matplotlib future`.
- [ ] Run `bash tests/local.sh`; expect PASS. Commit.

### Task 2: CARLA server

**Files:** Create `steps/carla.sh`, `bin/carla-server`; modify `tests/local.sh`

**Interfaces (Produces):** `step_carla`; `carla-server [CARLA args]` starts `CarlaUE4.sh -RenderOffScreen` as user `carla`, on port 2000; `carla-server stop`.

- [ ] Add failing local tests with stubbed `curl`/`df`: no marker means extraction is redone; marker present means no download; under 40 GB free (55 GB with maps) exits non-zero and prints the need.
- [ ] Implement: `curl -C -` into `$WS/downloads`; handle an already complete file; write `$CARLA_DIR/.installed` only after extraction succeeds; delete the archive afterwards; maps have their own marker `.maps-installed`.
- [ ] Create user `carla` if missing, give it ownership of `$CARLA_DIR` and the GPU device groups it needs.
- [ ] Add `$CARLA_DIR/PythonAPI/carla` to the venv with a `.pth` file.
- [ ] `carla-server`: use `runuser`; if port 2000 already listens, say so and exit 0.
- [ ] Run local tests; expect PASS. Commit.

### Task 3: Neovim, tmux, zsh

**Files:** Create `steps/tools.sh`, `steps/shell.sh`, `config/**`; modify `tests/local.sh`

**Interfaces (Consumes):** `install_config`, `have`, `VENV`.

- [ ] Copy from the Mac: `~/.tmux.conf`, `~/tmux_fib.sh`, `~/.config/starship.toml`, and `.zshrc aliases.zsh exports.zsh evals.zsh custom_command.zsh` from `~/.config/zsh`. Read every line for secrets before committing.
- [ ] Add failing local tests: `config/zsh/exports.zsh` sets `UV_PYTHON` only when `$OSTYPE == darwin*`; `.zshrc` loads `zsh-system-clipboard` only on darwin.
- [ ] Make those two edits in the repo copies only. Run local tests; expect PASS.
- [ ] `step_tools`: Neovim, sesh, gum and fzf (≥0.48) from GitHub release tarballs, skipped if present; eza, zoxide, trash-cli from apt; starship and atuin from their release binaries.
- [ ] `step_shell`: clone Zap (`--branch release-v1`) to `~/.local/share/zap` if missing; install configs; write `~/.zshenv` setting `ZDOTDIR`; create `~/.config/.zsh_env`; if `~/.config/git/.gitconfig` is missing and `~/.gitconfig` exists, link it; link `~/.venv/base/.venv` to `$VENV`; clone tpm if missing and run `install_plugins`; `chsh -s "$(command -v zsh)"`.
- [ ] Commit.

### Task 4: Viewing

**Files:** Create `steps/desktop.sh`, `bin/carla-view`, `bin/carla-stream`

**Interfaces (Produces):**
- `carla-view [stop]`: TigerVNC display `:1` at 1280x720 plus noVNC on `127.0.0.1:6080`; windows use `DISPLAY=:1`.
- `carla-stream`: MPEG-TS on stdout from `x11grab` of `:1`, `h264_nvenc`, 30 fps, 4M, low-latency preset; all messages to stderr; exits non-zero if the desktop is not running.
- Mac use: `ssh box carla-stream | ffplay -fflags nobuffer -flags low_delay -framedrop -i -`

- [ ] `step_desktop`: apt install `tigervnc-standalone-server novnc websockify` and a light window manager (`openbox xterm`); link `bin/*` into `/usr/local/bin`.
- [ ] Implement both commands. VNC without a password is acceptable only with the localhost-only bind.
- [ ] Run local tests; expect PASS. Commit.

### Task 5: Box test, README, push

**Files:** Create `tests/check.sh`, `README.md`; add the check step to `setup.sh`

- [ ] `tests/check.sh` asserts: venv Python is 3.10; `torch.cuda.is_available()` and a GPU matrix multiply works; all modules and `agents.navigation.global_route_planner` import; `carla-server` starts and a client reports server version `0.9.15` within 120 s, then stops it (leave an already running server alone); `nvim`, `tmux`, `zsh`, `sesh`, `gum` run; `ss -ltn` shows 5901 and 6080 only on `127.0.0.1`.
- [ ] README: `ssh-add`, `ssh -A -L 6080:localhost:6080 box`, clone, `./setup.sh [--maps]`, both viewing modes, `brew install ffmpeg`, what recycle/destroy wipes.
- [ ] Create `henrytang05/vast-setup` with `gh repo create --private`, push, confirm visibility is `PRIVATE`.
- [ ] On `box`: clone with `ssh -A`, run `./setup.sh`; expect all checks to pass.
- [ ] Run it again; expect success, no downloads, and unchanged config checksums and `.bak` files.
- [ ] `zsh -ic 'uv pip list; command -v python'`: no errors; python is under `/workspace/venv` or the `~/.venv/base` link, and the list includes `carla 0.9.15`.
- [ ] Run `carla-view` twice, start `manual_control.py`, screenshot `:1` and look at it. Capture 10 s of `carla-stream`; report measured bitrate and fps.
- [ ] The user confirms both viewing modes from the Mac. Commit and push any fixes.
