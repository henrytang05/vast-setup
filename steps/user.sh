# The "carla" user: you log in as carla, and the environment is set up for carla.
# CARLA also refuses to run as root.

# Add root's SSH keys to carla's, so the keys that open root open carla too.
# Keys carla already has are kept.
carla_ssh_keys() {
  local src=/root/.ssh/authorized_keys dest=$ENV_HOME/.ssh/authorized_keys tmp
  [ -f "$src" ] || return 0
  install -d -m 700 -o "$ENV_USER" -g "$ENV_USER" "$ENV_HOME/.ssh"
  tmp=$(mktemp)
  # carla's file is missing on the first run.
  if [ -f "$dest" ]; then cat "$dest" "$src"; else cat "$src"; fi | awk 'NF && !seen[$0]++' > "$tmp"
  install -m 600 -o "$ENV_USER" -g "$ENV_USER" "$tmp" "$dest"
  rm -f "$tmp"
}

step_user() {
  local g zsh_bin
  zsh_bin=$(command -v zsh)
  if ! id "$ENV_USER" >/dev/null 2>&1; then
    useradd --create-home --shell "$zsh_bin" "$ENV_USER"
    log "created user $ENV_USER"
  fi
  [ "$(getent passwd "$ENV_USER" | cut -d: -f7)" = "$zsh_bin" ] || usermod -s "$zsh_bin" "$ENV_USER"
  # video/render: the GPU. sudo: apt and other admin work without a password.
  for g in video render sudo; do
    if getent group "$g" >/dev/null; then usermod -aG "$g" "$ENV_USER"; fi
  done
  echo "$ENV_USER ALL=(ALL) NOPASSWD:ALL" > "/etc/sudoers.d/90-$ENV_USER"
  chmod 440 "/etc/sudoers.d/90-$ENV_USER"
  carla_ssh_keys
  # Git identity: start from root's if carla has none.
  if [ -f /root/.gitconfig ] && [ ! -e "$ENV_HOME/.gitconfig" ]; then
    install -m 644 -o "$ENV_USER" -g "$ENV_USER" /root/.gitconfig "$ENV_HOME/.gitconfig"
  fi
  # The zsh config keeps Hugging Face downloads here.
  mkdir -p "$(hf_home_dir)"
  own_by "$(hf_home_dir)"
}
