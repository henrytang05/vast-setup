# vast-setup: design

## Goal
A private GitHub repo `henrytang05/vast-setup`. On the SSH box:

    git clone git@github.com:henrytang05/vast-setup.git
    cd vast-setup && ./setup.sh

Target: vast.ai base image, Ubuntu 24.04, x86_64, NVIDIA GPU. `setup.sh` runs as root; the environment is set up for a `carla` user (root's SSH keys, passwordless sudo, zsh), and you work as carla.

## Approaches
- **A. Clone on the box, run `./setup.sh` (chosen).** Simple and easy to edit. The box needs GitHub access (`ssh -A`).
- **B. Push setup from the Mac over SSH.** No GitHub access on the box, but not a clone-and-run workflow.
- **C. Prebuilt Docker image.** Faster new boxes, but a very large image to maintain.

## What setup.sh does
It is safe to run again: finished steps are skipped.

1. **System packages:** the libraries CARLA needs, plus basic tools.
2. **uv:** install only if missing.
3. **Python:** a Python 3.10 environment at `/workspace/venv` with PyTorch, torchvision, and the CARLA modules below. PyTorch uses CUDA 12.8 builds, which also cover RTX 50-series cards.
4. **CARLA 0.9.15 server:** downloaded to `/workspace/carla`, with a resumable download. Extra maps only with `./setup.sh --maps`.
5. **Non-root CARLA:** a `carla-server` command that starts it headless as a normal user, even when called as root.
6. **Neovim:** the latest stable release with your config (added 2026-12-01, without `break.mp3`), the tools it needs (ripgrep, fd, lazygit, tree-sitter, Node, Rust, fortune, cowsay, sqlite) and plugins pinned by `lazy-lock.json`.
7. **tmux:** your `.tmux.conf`, `tmux_fib.sh`, `sesh`, `gum` and the plugins.
8. **zsh:** install zsh and Zap, copy your zsh config and `starship.toml`, and install the tools the config uses: eza, fzf 0.48 or newer, zoxide, starship, atuin, trash-cli, jq. Zap is cloned directly so its installer cannot overwrite `.zshrc`. zsh becomes the default shell. `~/.venv/base/.venv` links to `/workspace/venv`, so your config activates it unchanged. Two edits to the repo copy: the macOS `pb` clipboard plugin and `UV_PYTHON=3.12` apply only on macOS (the latter would point `uv pip` away from the 3.10 environment).
9. **Visualization:** a small virtual desktop (TigerVNC with noVNC). A `carla-view` command starts it, listening only on the box itself. On the Mac, run `ssh -A -L 6080:localhost:6080 box` and open `http://localhost:6080/vnc.html`.
10. **Check:** report versions, confirm PyTorch sees the GPU, then start CARLA briefly and connect to it from Python.

If a step fails, the script stops and says which one.

## Course environment (setup-course.sh)
A second user, `course`, set up to match the Coursera "CARLA Setup Guide (Ubuntu)":
CARLA 0.8.4 (the course's modified build) in `~/opt/CarlaSimulator`, Python 3.6 in
`~/opt/py36` (conda-forge via micromamba; uv has no Python below 3.8), packages from
the simulator's `requirements.txt` installed with `pip --user` as the guide does.
The archive comes from the course's signed download link, given on each run until
installed; it is never stored elsewhere or printed. The steps that set up a user
(user, shell, nvim) take the user from `ENV_USER`, so both users get the same zsh,
tmux and Neovim setup. One shared zsh config: `~/opt/py36/bin` goes first on PATH
when it exists, the 0.9.15 venv is activated when it exists.

On the VNC desktop, OpenGL is Mesa llvmpipe and UE 4.18 asserts in
`IsRHIDeviceIntel()` on the first frame; `-vulkan` uses the GPU. Tried and failed
to make Vulkan the default: `TargetedRHIs` in `Saved/Config/LinuxNoEditor/Engine.ini`
(with `-`/`+` and with `ClearArray`) and `UE4CommandLine.txt`. So the course user
gets a login reminder instead.

The desktop step also installs VirtualGL (release .deb, version pinned in
`steps/desktop.sh`). `vglrun APP` sends APP's OpenGL to the GPU through EGL
(`VGL_DISPLAY=egl` in zshenv: no GPU X server needed), so the course build runs
windowed with OpenGL as the guide expects. Sunshine/Moonlight was considered as a
noVNC replacement and dropped: vast forwards no UDP ports and has no `/dev/uinput`.

## CARLA Python modules
| Module | Needed for |
|---|---|
| `carla==0.9.15` | Client API (there is a Linux Python 3.10 build, none for macOS) |
| `numpy<2` | Camera and sensor data |
| `networkx`, `shapely` | The `agents` route planner and driving agents |
| `pygame` | Live windows such as `manual_control.py` |
| `opencv-python`, `Pillow`, `matplotlib` | Saving images, video and plots |
| `future` | Listed by CARLA's example scripts |

The `agents` folder from the CARLA download is added to the environment's import path. `open3d` (3D lidar viewer) is left out. CARLA's old version pins for numpy and shapely are not used.

## Seeing the simulator on the Mac
CARLA 0.9.15 has no macOS build, so everything runs on the box and the Mac shows it in a browser.
- **Virtual desktop in the browser (chosen):** runs CARLA's own windows: `manual_control.py` (follow and drive a car) and `no_rendering_mode.py` (top-down map), plus your pygame scripts. Keyboard control works. Smoothness depends on your network.
- **Video stream web page:** lighter, but view only, and needs custom viewer code.

The CARLA server itself stays headless. You watch it through these client windows.

One virtual desktop, two ways to use it:
- **Control (`carla-view`):** noVNC in the browser, for clicking and driving.
- **Watch (`carla-stream`):** captures the virtual desktop, encodes it as H.264 on the GPU (NVENC), aiming for 720p, 30 fps, about 4 Mbit/s, and sends it over SSH to `ffplay` on the Mac (`brew install ffmpeg`). View only.

Measured 2026-12-01: 12 ms round trip, about 7 Mbit/s download (one 20 MB test), NVENC passed a short 720p test.

## Not included
- Your zsh history. Only the config files are copied.
- Ollama, so the `nl` command will not work on the box. Other macOS or desktop-only aliases will not work either.
- Starting automatically at boot.
- Tokens or keys: none go in the repo.
- Backups of your data. Recycle or destroy still wipes the disk.

## Repo contents
`setup.sh`, `config/.tmux.conf`, `config/tmux_fib.sh`, `config/zsh/` ( `.zshrc`, `aliases.zsh`, `exports.zsh`, `evals.zsh`, plus `custom_command.zsh`), `config/starship.toml`, `README.md` (including the `ssh -A` steps), and this file.

The configs are copies. If you change them on your Mac, update the repo too.

## How it gets tested
Run `setup.sh` on `box`, which installs everything above there, then run it a second time to confirm that a second run succeeds, skips finished steps and adds no duplicate lines. Then open an interactive zsh to check it loads without errors, and take a screenshot of a CARLA window on the virtual desktop. You confirm the browser view from your Mac.
