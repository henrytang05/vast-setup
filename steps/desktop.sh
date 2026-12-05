# Virtual desktop (TigerVNC + noVNC) and the carla-* commands.
# VirtualGL: the VNC desktop only has software OpenGL (llvmpipe); `vglrun APP`
# renders APP's OpenGL on the GPU instead (VGL_DISPLAY=egl, set in zshenv).
VGL_VERSION=3.1.5

vgl_install() {
  # dpkg reports the release with a build date, e.g. 3.1.5-20260814.
  case "$(dpkg-query -W -f='${Version}' virtualgl 2>/dev/null)" in
    "$VGL_VERSION" | "$VGL_VERSION"-*) return 0 ;;
  esac
  local deb=${TMPDIR:-/tmp}/virtualgl_${VGL_VERSION}_amd64.deb
  log "install VirtualGL $VGL_VERSION"
  download "https://github.com/VirtualGL/virtualgl/releases/download/$VGL_VERSION/virtualgl_${VGL_VERSION}_amd64.deb" "$deb"
  DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "$deb"
  rm -f "$deb"
}

step_desktop() {
  local f
  apt_ensure tigervnc-standalone-server novnc websockify openbox xterm mesa-utils
  vgl_install
  for f in "$ROOT"/bin/*; do
    ln -sfn "$f" "/usr/local/bin/$(basename "$f")"
  done
}
