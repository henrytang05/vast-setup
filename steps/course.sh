# The Coursera course environment: Python 3.6 and the course's CARLA 0.8.4 build,
# laid out the way the course setup guide expects ($HOME/opt/CarlaSimulator).
COURSE_GB=10   # archive plus extracted files
COURSE_PY=3.6

# The host part of a URL, for logs: the full course link carries a signature.
url_host() { # URL
  local h=${1#*://}
  h=${h%%[/?#]*}
  echo "${h##*@}"
}

# 0 if every entry of the archive is inside CarlaSimulator/ and none climbs out with "..".
course_archive_ok() { # ARCHIVE
  local list
  list=$(tar -tzf "$1" 2>/dev/null) || return 1
  [ -n "$list" ] || return 1
  if grep -vE '^CarlaSimulator(/|$)' <<<"$list" | grep -q .; then return 1; fi
  if grep -qE '(^|/)\.\.(/|$)' <<<"$list"; then return 1; fi
}

# As the course user: micromamba and a Python 3.6 environment in ~/opt/py36.
course_python_env() {
  local mm=$HOME/.local/bin/micromamba env=$HOME/opt/py36
  if "$env/bin/python" -c "import sys; assert sys.version_info[:2] == (3, 6)" 2>/dev/null; then
    return 0
  fi
  if [ ! -x "$mm" ]; then
    mkdir -p "$HOME/.local/bin"
    curl -fsSL --retry 3 https://micro.mamba.pm/api/micromamba/linux-64/latest |
      tar -xj -C "$HOME/.local/bin" --strip-components=1 bin/micromamba
  fi
  rm -rf "$env"   # a half-made environment from an interrupted run
  mkdir -p "$HOME/opt"
  MAMBA_ROOT_PREFIX=$HOME/.local/share/micromamba \
    "$mm" create -y -q -p "$env" -c conda-forge "python=$COURSE_PY" pip
  log "installed Python $COURSE_PY in ~/opt/py36"
}

# As the course user: download, check and extract the simulator into ~/opt.
course_files() {
  local opt=$HOME/opt dir=$HOME/opt/CarlaSimulator archive=$HOME/opt/CarlaUE4Ubuntu.tar.gz
  local used free rc=0
  [ -f "$dir/.installed" ] && return 0
  if [ -z "${COURSE_URL:-}" ] && [ ! -f "$archive" ]; then
    echo "The course simulator is not installed yet. Run: ./setup-course.sh '<link>'" >&2
    echo "(the download link of CarlaUE4Ubuntu.tar.gz on the course page, in single quotes)" >&2
    return 1
  fi
  mkdir -p "$opt"
  # Space already taken by a kept or partial archive counts towards the need.
  used=$(( ($(file_size "$archive.part") + $(file_size "$archive")) / 1073741824 ))
  free=$(( $(free_gb "$opt") + used ))
  if [ "$free" -lt "$COURSE_GB" ]; then
    echo "Not enough disk space: need $COURSE_GB GB free in $opt, have $free GB." >&2
    return 1
  fi
  if [ ! -f "$archive" ]; then
    log "downloading the course simulator from $(url_host "$COURSE_URL")"
    download "$COURSE_URL" "$archive" || rc=$?
    if [ "$rc" -eq 22 ]; then
      echo "Download refused: link expired or wrong, copy a fresh one from the course page." >&2
      return 1
    elif [ "$rc" -ne 0 ]; then
      echo "Download failed (curl exit $rc). Run again to resume." >&2
      return 1
    fi
  fi
  if ! course_archive_ok "$archive"; then
    echo "The download is not the course simulator (or is damaged); deleted it. Check the link." >&2
    rm -f "$archive"
    return 1
  fi
  if [ -e "$dir" ] && [ ! -e "$opt/.course-extracting" ]; then
    echo "$dir exists but was not installed by this setup (your own copy?). Leaving it alone." >&2
    echo "Move it away (e.g. mv ~/opt/CarlaSimulator ~/opt/CarlaSimulator.mine) and run again." >&2
    return 1
  fi
  touch "$opt/.course-extracting"
  rm -rf "$dir"   # files from an interrupted extraction (the marker says it was ours)
  log "extracting the course simulator"
  if ! tar -xzf "$archive" -C "$opt"; then
    echo "Extracting failed. If the disk is not full, run again." >&2
    return 1
  fi
  touch "$dir/.installed"
  rm -f "$archive" "$opt/.course-extracting"
}

# As the course user: the client's Python packages, the way the guide installs them.
course_requirements() {
  local req=$HOME/opt/CarlaSimulator/requirements.txt marker
  marker=$HOME/opt/py36/.requirements-$(sha256sum "$req" | cut -c1-16)
  [ -f "$marker" ] && return 0
  "$HOME/opt/py36/bin/python3" -m pip install -q -r "$req" --user
  touch "$marker"
}

# As the course user. On the VNC desktop OpenGL is software (llvmpipe) and this UE 4.18
# build crashes on its first frame; Vulkan uses the GPU. The build only picks Vulkan
# from the command line (config overrides were tried), so remind at login.
course_vulkan_hint() {
  install_config "$ROOT/config/course/zlogin" "$HOME/.config/zsh/.zlogin"
}

step_course_python() {
  apt_ensure bzip2   # micromamba comes as .tar.bz2
  as_user course_python_env
}

step_course_carla() {
  as_user course_files
  as_user course_requirements
  as_user course_vulkan_hint
}
