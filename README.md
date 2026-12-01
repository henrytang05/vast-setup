# vast-setup

Sets up a vast.ai box (Ubuntu 24.04, NVIDIA GPU, root) with Python 3.10, PyTorch,
CARLA 0.9.15, uv, Neovim, tmux and zsh.

## Set up a box

On the Mac, load your GitHub key, then connect with agent forwarding:

    ssh-add ~/.ssh/<your-github-key>
    ssh -A -L 6080:localhost:6080 box

`box` is a host in `~/.ssh/config`. Update its address for each new instance.

On the box:

    git clone git@github.com:henrytang05/vast-setup.git
    cd vast-setup && ./setup.sh          # --maps adds the extra maps (7.4 GB)

Run `./setup.sh` again at any time; finished steps are skipped. The first run
downloads CARLA (8.4 GB) and needs 40 GB free (55 GB with maps). Then log out
and back in to get zsh.

Anyone who controls the rented host can use a forwarded key while you are
connected. Connect without `-A` when you do not need GitHub.

## Use CARLA

    carla-server            # headless, port 2000 (run it in a tmux window)
    carla-server stop
    carla-view              # start the virtual desktop
    cd /workspace/carla/PythonAPI/examples
    python manual_control.py        # follow and drive a car
    python no_rendering_mode.py     # top-down map

The Python environment is `/workspace/venv` (zsh activates it).

## Watch from the Mac

- **Control:** open <http://localhost:6080/vnc.html> (needs the `-L 6080` above).
- **Watch, smoother, view only:** `brew install ffmpeg`, then on the Mac:

      ssh box carla-stream | ffplay -fflags nobuffer -flags low_delay -framedrop -i -

  On a slow connection lower the bitrate: `ssh box carla-stream 2M | ffplay ...`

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
