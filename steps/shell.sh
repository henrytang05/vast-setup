# zsh with Zap, and the tmux config.
ZSH_FILES=(.zshrc aliases.zsh exports.zsh evals.zsh custom_command.zsh)

clone_once() { # URL DIR [git clone options]
  local url=$1 dir=$2
  shift 2
  [ -d "$dir/.git" ] && return 0
  rm -rf "$dir.tmp"
  git clone -q --depth 1 "$@" "$url" "$dir.tmp"
  mv "$dir.tmp" "$dir"
}

install_zsh_config() {
  local f
  # Cloned directly: Zap's installer would overwrite .zshrc.
  mkdir -p "$HOME/.local/share"
  clone_once https://github.com/zap-zsh/zap.git "$HOME/.local/share/zap" --branch release-v1
  for f in "${ZSH_FILES[@]}"; do
    install_config "$ROOT/config/zsh/$f" "$HOME/.config/zsh/$f"
  done
  install_config "$ROOT/config/zshenv" "$HOME/.zshenv"
  install_config "$ROOT/config/starship.toml" "$HOME/.config/starship.toml"
  mkdir -p "$HOME/.config/.zsh_env" "$HOME/.config/git"
  # The config points GIT_CONFIG_GLOBAL here.
  if [ ! -e "$HOME/.config/git/.gitconfig" ] && [ -f "$HOME/.gitconfig" ]; then
    ln -s "$HOME/.gitconfig" "$HOME/.config/git/.gitconfig"
  fi
  # The config activates ~/.venv/base/.venv when it exists. Only setup.sh has a VENV.
  [ -n "${VENV:-}" ] || return 0
  mkdir -p "$HOME/.venv/base"
  if [ -L "$HOME/.venv/base/.venv" ] || [ ! -e "$HOME/.venv/base/.venv" ]; then
    ln -sfn "$VENV" "$HOME/.venv/base/.venv"
  else
    log "warning: $HOME/.venv/base/.venv is a real folder, leaving it alone"
  fi
}

install_tmux_config() {
  local tpm=$HOME/.tmux/plugins/tpm
  install_config "$ROOT/config/.tmux.conf" "$HOME/.tmux.conf"
  install_config "$ROOT/config/tmux_fib.sh" "$HOME/tmux_fib.sh"
  chmod +x "$HOME/tmux_fib.sh"
  mkdir -p "$HOME/.tmux/plugins"
  clone_once https://github.com/tmux-plugins/tpm.git "$tpm"
  # install_plugins needs a running server with the config loaded; installed plugins are skipped.
  tmux kill-session -t vast-setup 2>/dev/null || true   # left over from an interrupted run
  tmux new-session -d -s vast-setup
  # The config sets default-command to ${SHELL}, read from the server's environment.
  # A server started before the shell change still says bash.
  tmux set-environment -g SHELL "$(command -v zsh)"
  tmux source-file "$HOME/.tmux.conf"
  "$tpm/bin/install_plugins"
  tmux kill-session -t vast-setup
}

shell_config() { # as carla
  install_zsh_config
  install_tmux_config
  # First interactive start makes Zap download the plugins.
  zsh -ic true </dev/null || log "warning: zsh reported errors on first start"
}

# carla's login shell is set to zsh in the user step.
step_shell() { as_user shell_config; }
