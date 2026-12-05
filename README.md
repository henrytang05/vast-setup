# vast-setup

Sets up a vast.ai box (Ubuntu 24.04, NVIDIA GPU) for CARLA, as one or two users:

| Script | User | What you get |
|---|---|---|
| `./setup.sh` | `carla` | CARLA 0.9.15 in `/workspace/carla`, Python 3.10 venv with PyTorch |
| `./setup-course.sh '<link>'` | `course` | The Coursera course's CARLA 0.8.4 in `~/opt/CarlaSimulator`, Python 3.6 |

Both users get the same zsh, tmux, Neovim, btop and atuin setup, root's SSH
keys and passwordless `sudo`. Setup runs as root; root's own shell and config
are not changed. The two do not depend on each other: run either, or both in any
order. Each script is safe to run again; it only does what is missing.

## New instance: what to do

1. **Rent the box.** On vast.ai pick a plain template (e.g. NVIDIA CUDA,
   Ubuntu 24.04), an x86_64 machine with an NVIDIA GPU, and at least 100 GB of
   disk. Nothing runs at boot. When it is up, note the IP and SSH port from
   the instance's **Connect** button.

2. **Point your Mac at it.** In `~/.ssh/config`, set `HostName` and `Port` in
   both `box` and `box-course` (blocks below) to the new IP and port.

3. **Log in as root** (the users do not exist yet):

       ssh root@box

4. **Get the repo** into `/workspace`, not `/root` (the setup runs as carla or
   course, who cannot read `/root`; the scripts refuse to start from there):

       git clone https://github.com/henrytang05/vast-setup /workspace/vast-setup
       cd /workspace/vast-setup

5. **Run the setup you need** (each about 5-10 minutes, ends with a check and a
   time table):

       ./setup.sh                      # carla: CARLA 0.9.15 (--maps adds 7.4 GB of maps)
       ./setup-course.sh '<link>'      # course: the Coursera environment

   For the course, first copy a fresh download link: on the course page,
   right-click the `CarlaUE4Ubuntu.tar.gz` download and copy the link. It
   expires after about a day; keep the single quotes (it contains `&`).

6. **Log in as the user** from a new Mac terminal: `ssh box` (carla) or
   `ssh box-course` (course). From root, `su - carla` / `su - course` also works.

7. **Once per user, per box:** `atuin login` (shell history sync), and in
   Neovim `:Copilot auth`.

Disk: `./setup.sh` downloads CARLA (8.4 GB) and needs 40 GB free (55 GB with
maps); `./setup-course.sh` needs 10 GB. On a box set up before the carla user
existed, `./setup.sh` rebuilds `/workspace/venv` for carla.

### SSH config on the Mac

`box` forwards your SSH agent (for GitHub) and port 6080 (the desktop), and adds
your key to the agent by itself. Only `HostName` and `Port` change per instance.

    Host box
        HostName <ip>
        User carla
        Port <port>
        IdentityFile ~/.ssh/id_ed25519
        ForwardAgent yes
        AddKeysToAgent yes
        UseKeychain yes
        LocalForward 6080 localhost:6080
        LocalForward 8080 localhost:8080
        ServerAliveInterval 30
        ServerAliveCountMax 4
        SetEnv TERM=xterm-256color

    Host box-course
        HostName <ip>
        User course
        Port <port>
        IdentityFile ~/.ssh/id_ed25519
        AddKeysToAgent yes
        UseKeychain yes
        LocalForward 6080 localhost:6080
        ServerAliveInterval 30
        ServerAliveCountMax 4
        SetEnv TERM=xterm-256color

Only one session can hold port 6080 at a time; a second one prints "Address
already in use" and works otherwise.

Anyone who controls the rented host can use a forwarded key while you are
connected. Use `ssh -o ForwardAgent=no box` when you do not need GitHub.

## Use CARLA

`carla-server` and `carla-view` work from any directory. Run each in its own
tmux window:

1. Start CARLA (headless, port 2000; about 30 s to load):

       carla-server

2. Start the virtual desktop that CARLA windows open on:

       carla-view

3. Drive a car. The example scripts are in `PythonAPI/examples`, not in
   `/workspace/carla` itself:

       cd /workspace/carla/PythonAPI/examples
       python manual_control.py

   Open <http://localhost:6080/vnc.html> on the Mac to see and control it.

Other examples in the same folder: `python no_rendering_mode.py` (top-down map),
`python generate_traffic.py` (add cars and people). Stop CARLA with
`carla-server stop`, the desktop with `carla-view stop`.

The Python environment is `/workspace/venv`, owned by carla (zsh activates it).

## Course environment

For the Coursera course "CARLA Setup Guide (Ubuntu)". The guide's commands work
as written for the `course` user: `python3`, `python` and `pip` are Python 3.6,
and the simulator is in `~/opt/CarlaSimulator`.

1. On the course page, right-click the `CarlaUE4Ubuntu.tar.gz` download and copy
   the link. It expires after about a day.
2. As root: `./setup-course.sh '<link>'` (single quotes: the link has `&` in it).
   The box downloads the 2 GB archive itself (under a minute). The link is never
   printed. Once installed, `./setup-course.sh` reruns without a link.
3. Log in as course and follow the guide.

Differences from the guide on this box:

- **Start windowed runs with `vglrun` (or add `-vulkan`).** The desktop's own OpenGL
  is software rendering, and this CARLA build crashes on it. `vglrun` (VirtualGL)
  renders the window's OpenGL on the GPU. Start `carla-view` first, then:

      vglrun ./CarlaUE4.sh -windowed -carla-no-networking

  A reminder is printed at each login. Server mode without a window needs nothing:

      DISPLAY= SDL_VIDEODRIVER=offscreen ./CarlaUE4.sh -carla-server -benchmark -fps=20

- **One CARLA at a time.** carla's 0.9.15 and the course's 0.8.4 both use port
  2000 and the one GPU and desktop.
- Python 3.6 comes from conda-forge (micromamba) in `~/opt/py36`; uv has nothing
  older than 3.8. The client packages are the newest that support 3.6.
- Run `atuin login` yourself for each user.

## Watch from the Mac

- **Control:** open <http://localhost:6080/vnc.html> (`ssh box` forwards port 6080).
- **Watch, smoother, view only:** `brew install ffmpeg`, then on the Mac:

      ssh -o ClearAllForwardings=yes box carla-stream | ffplay -fflags nobuffer -flags low_delay -framedrop -i -

  `ClearAllForwardings` stops this second connection from trying to forward the
  ports your open `ssh box` session already holds ("Address already in use").
  On a slow connection lower the bitrate: `ssh -o ClearAllForwardings=yes box carla-stream 2M | ffplay ...`

## What survives

Stop/start keeps everything. **Recycle or destroy wipes the disk**, including
`/workspace` unless it is a separate volume. Push your work somewhere first.

## Notes

- Files in `config/` are copies from the Mac. Edit them here; `setup.sh` replaces
  the ones on the box and keeps the first original as `*.bak`.
- Neovim uses your config, with plugin versions pinned by `config/nvim/lazy-lock.json`.
  Language servers and parsers finish installing the first time you open files.
  Sign in to Copilot on each new box with `:Copilot auth`.
- The `nl` command needs Ollama, which is not installed.
- Test: `bash tests/local.sh` (any machine); on the box `bash tests/check.sh` as carla,
  `bash tests/check-course.sh` as course.
