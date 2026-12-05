# The "carla" user: you log in as carla, and the environment is set up for carla.
# CARLA also refuses to run as root.

# Add root's SSH keys to carla's, so the keys that open root open carla too.
# Keys carla already has are kept.
carla_ssh_keys() {
  local src=/root/.ssh/authorized_keys dest=$CARLA_HOME/.ssh/authorized_keys tmp
  [ -f "$src" ] || return 0
  install -d -m 700 -o "$CARLA_USER" -g "$CARLA_USER" "$CARLA_HOME/.ssh"
  tmp=$(mktemp)
  # carla's file is missing on the first run.
  if [ -f "$dest" ]; then cat "$dest" "$src"; else cat "$src"; fi | awk 'NF && !seen[$0]++' > "$tmp"
  install -m 600 -o "$CARLA_USER" -g "$CARLA_USER" "$tmp" "$dest"
  rm -f "$tmp"
}

step_user() {
  local g zsh_bin
  zsh_bin=$(command -v zsh)
  if ! id "$CARLA_USER" >/dev/null 2>&1; then
    useradd --create-home --shell "$zsh_bin" "$CARLA_USER"
    log "created user $CARLA_USER"
  fi
  [ "$(getent passwd "$CARLA_USER" | cut -d: -f7)" = "$zsh_bin" ] || usermod -s "$zsh_bin" "$CARLA_USER"
  # video/render: the GPU. sudo: apt and other admin work without a password.
  for g in video render sudo; do
    if getent group "$g" >/dev/null; then usermod -aG "$g" "$CARLA_USER"; fi
  done
  echo "$CARLA_USER ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/90-carla
  chmod 440 /etc/sudoers.d/90-carla
  carla_ssh_keys
  # Git identity: start from root's if carla has none.
  if [ -f /root/.gitconfig ] && [ ! -e "$CARLA_HOME/.gitconfig" ]; then
    install -m 644 -o "$CARLA_USER" -g "$CARLA_USER" /root/.gitconfig "$CARLA_HOME/.gitconfig"
  fi
  # The zsh config keeps Hugging Face downloads here.
  mkdir -p "$WS/.hf_home"
  own_by_carla "$WS/.hf_home"
}
