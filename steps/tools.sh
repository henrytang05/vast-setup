# Neovim and the command line tools the tmux and zsh configs use.

latest_tag() { # OWNER/REPO -> e.g. v1.2.3, without using the rate-limited API
  local url
  url=$(curl -fsSLI -o /dev/null -w '%{url_effective}' "https://github.com/$1/releases/latest")
  echo "${url##*/}"
}

# Download a release tarball and put one binary from it into /usr/local/bin.
release_binary() { # NAME URL
  local name=$1 url=$2 tmp
  tmp=$(mktemp -d)
  curl -fsSL --retry 3 "$url" | tar -xzf - -C "$tmp"
  install -m 755 "$(find "$tmp" -type f -name "$name" | head -n 1)" "/usr/local/bin/$name"
  rm -rf "$tmp"
  log "installed $name"
}

install_neovim() {
  [ -x /opt/nvim-linux-x86_64/bin/nvim ] && return 0
  local tmp
  tmp=$(mktemp -d)
  curl -fsSL --retry 3 https://github.com/neovim/neovim/releases/latest/download/nvim-linux-x86_64.tar.gz |
    tar -xzf - -C "$tmp"
  rm -rf /opt/nvim-linux-x86_64
  mv "$tmp/nvim-linux-x86_64" /opt/
  ln -sfn /opt/nvim-linux-x86_64/bin/nvim /usr/local/bin/nvim
  rm -rf "$tmp"
  log "installed neovim"
}

fzf_new_enough() { # the zsh config needs `fzf --zsh`, added in 0.48
  have fzf && fzf --zsh >/dev/null 2>&1
}

step_tools() {
  local tag
  apt_ensure eza zoxide trash-cli btop
  install_neovim
  if ! fzf_new_enough; then
    tag=$(latest_tag junegunn/fzf)
    release_binary fzf "https://github.com/junegunn/fzf/releases/download/$tag/fzf-${tag#v}-linux_amd64.tar.gz"
  fi
  have sesh || release_binary sesh https://github.com/joshmedeski/sesh/releases/latest/download/sesh_Linux_x86_64.tar.gz
  if ! have gum; then
    tag=$(latest_tag charmbracelet/gum)
    release_binary gum "https://github.com/charmbracelet/gum/releases/download/$tag/gum_${tag#v}_Linux_x86_64.tar.gz"
  fi
  have starship || release_binary starship https://github.com/starship/starship/releases/latest/download/starship-x86_64-unknown-linux-musl.tar.gz
  have atuin || release_binary atuin https://github.com/atuinsh/atuin/releases/latest/download/atuin-x86_64-unknown-linux-musl.tar.gz
}
