# The Neovim config, its tools and its plugins.
NVIM_PACKAGES=(build-essential unzip ripgrep fd-find fortune-mod cowsay libsqlite3-dev python3-venv)

install_node() { # Mason and Copilot need node and npm on PATH
  have npm && return 0
  local bin b
  bin=$(ls -d /opt/nvm/versions/node/*/bin 2>/dev/null | sort -V | tail -n 1)
  if [ -n "$bin" ]; then
    # vast.ai ships Node through nvm, which only bash login shells load.
    for b in node npm npx; do ln -sfn "$bin/$b" "/usr/local/bin/$b"; done
  else
    apt_ensure nodejs npm
  fi
}

install_nvim_tools() {
  local tag b
  apt_ensure "${NVIM_PACKAGES[@]}"
  ln -sfn "$(command -v fdfind)" /usr/local/bin/fd
  for b in fortune cowsay; do ln -sfn "/usr/games/$b" "/usr/local/bin/$b"; done
  install_node
  if ! have lazygit; then
    tag=$(latest_tag jesseduffield/lazygit)
    release_binary lazygit "https://github.com/jesseduffield/lazygit/releases/download/$tag/lazygit_${tag#v}_linux_x86_64.tar.gz"
  fi
  if ! have tree-sitter; then
    curl -fsSL --retry 3 https://github.com/tree-sitter/tree-sitter/releases/latest/download/tree-sitter-linux-x64.gz |
      gunzip > /usr/local/bin/tree-sitter.tmp
    chmod 755 /usr/local/bin/tree-sitter.tmp
    mv /usr/local/bin/tree-sitter.tmp /usr/local/bin/tree-sitter
  fi
  as_user install_rust
  fix_rust_links
}

# Each user has their own Rust in ~/.cargo (on PATH through exports.zsh). Older setups
# linked carla's into /usr/local/bin, which other users cannot read: remove those links.
fix_rust_links() { # [DIR]
  local dir=${1:-/usr/local/bin} b
  for b in cargo rustc rustup; do
    if [ -L "$dir/$b" ]; then rm -f "$dir/$b"; fi
  done
}

install_rust() { # as carla; CodeSnap is built with cargo
  [ -x "$HOME/.cargo/bin/cargo" ] && return 0
  curl -fsSL https://sh.rustup.rs | sh -s -- -y --profile minimal --no-modify-path
}

install_nvim_config() {
  local f
  while IFS= read -r f; do
    install_config "$ROOT/config/nvim/$f" "$HOME/.config/nvim/$f"
  done < <(cd "$ROOT/config/nvim" && find . -type f | sed 's|^\./||')
}

# Install the plugin versions pinned in lazy-lock.json, once per version of that file.
install_nvim_plugins() {
  local marker=$HOME/.local/state/vast-setup/nvim-lock.sha sum
  sum=$(sha256sum "$ROOT/config/nvim/lazy-lock.json" | awk '{print $1}')
  [ "$(cat "$marker" 2>/dev/null)" = "$sum" ] && return 0
  log "installing Neovim plugins (takes a few minutes)"
  # Plugin builds (CodeSnap) need this user's cargo.
  PATH="$HOME/.cargo/bin:$PATH" nvim --headless "+Lazy! restore" +qa </dev/null
  # lazy may rewrite the lock file while installing; put the pinned one back.
  cp "$ROOT/config/nvim/lazy-lock.json" "$HOME/.config/nvim/lazy-lock.json"
  mkdir -p "$(dirname "$marker")"
  echo "$sum" > "$marker"
}

step_nvim() {
  install_nvim_tools
  as_user install_nvim_config
  as_user install_nvim_plugins
}
