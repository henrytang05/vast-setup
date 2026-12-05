# vast-setup

Sets up a vast.ai box (Ubuntu 24.04, NVIDIA GPU) with Python 3.10, PyTorch,
CARLA 0.9.15, uv, Neovim, tmux and zsh.

Setup runs as root, but the environment is for a user called **carla**: zsh,
tmux, Neovim, Rust and the Python venv are set up in `/home/carla`, and you log
in as carla. carla gets root's SSH keys and passwordless `sudo`. Root's own
shell and config are not changed.

## Set up a box

Launch an instance with the **CARLA box** template on vast.ai (x86_64, 100 GB
disk). Its `PROVISIONING_SCRIPT` variable runs `provision.sh` at boot, which
clones this repo to `/workspace/vast-setup` and runs `./setup.sh`, about 10
minutes. Template settings: copy of the NVIDIA CUDA template, plus

    PROVISIONING_SCRIPT=https://raw.githubusercontent.com/henrytang05/vast-setup/main/provision.sh
    VAST_SETUP_ARGS=--maps        # optional
    extra filters: cpu_arch=amd64 cuda_max_good>=12.4 compute_cap>600

Then on the Mac:

    ssh root@box   # carla does not exist until setup has run
    tail -f /var/log/portal/provisioning.log     # watch setup; ends with the time table

After setup, log in with `ssh box` (as carla).

`box` is a host in `~/.ssh/config` that forwards your SSH agent (for GitHub) and
port 6080 (the desktop), and adds your key to the agent by itself. Update its
`HostName` and `Port` for each new instance:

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

Without the template, on the box:

    git clone https://github.com/henrytang05/vast-setup /workspace/vast-setup
    cd /workspace/vast-setup && ./setup.sh   # as root; --maps adds the extra maps (7.4 GB)

Run `./setup.sh` again at any time (as root, or `sudo ./setup.sh` as carla);
finished steps are skipped. Keep the repo where carla can read it, such as
`/workspace`, not `/root`. The first run downloads CARLA (8.4 GB) and needs 40 GB
free (55 GB with maps). On a box set up before the carla user existed, the run
rebuilds `/workspace/venv` for carla (the old one used root's Python).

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
- Test: `bash tests/local.sh` (any machine), `bash tests/check.sh` (box).
