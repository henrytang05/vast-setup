# Virtual desktop (TigerVNC + noVNC) and the carla-* commands.
step_desktop() {
  local f
  apt_ensure tigervnc-standalone-server novnc websockify openbox xterm
  for f in "$ROOT"/bin/*; do
    ln -sfn "$f" "/usr/local/bin/$(basename "$f")"
  done
}
