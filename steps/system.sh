# apt packages: CARLA runtime libraries and basic tools.
SYSTEM_PACKAGES=(
  libomp5 libvulkan1 vulkan-tools libsdl2-2.0-0 xdg-user-dirs libjpeg-turbo8 libtiff6
  git curl ca-certificates tmux zsh ffmpeg jq iproute2 sudo
)

# Install only the packages that are missing.
apt_ensure() {
  local p missing=()
  for p in "$@"; do
    dpkg-query -W -f='${Status}' "$p" 2>/dev/null | grep -q 'ok installed' || missing+=("$p")
  done
  [ "${#missing[@]}" -eq 0 ] && return 0
  log "apt install: ${missing[*]}"
  apt-get update -qq
  DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends "${missing[@]}"
}

step_system() { apt_ensure "${SYSTEM_PACKAGES[@]}"; }
