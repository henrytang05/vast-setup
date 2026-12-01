# CARLA 0.9.15 server.
CARLA_BASE=https://carla-releases.s3.us-east-005.backblazeb2.com/Linux
CARLA_GB=40   # archive plus extracted files, with headroom
MAPS_GB=15

free_gb() { df -Pk "$1" | awk 'NR==2 {print int($4 / 1024 / 1024)}'; }
file_size() { if [ -f "$1" ]; then wc -c < "$1" | tr -d ' '; else echo 0; fi; }
remote_size() { curl -fsIL "$1" | tr -d '\r' | awk 'tolower($1)=="content-length:" {n=$2} END {print n}'; }

# Download resumably into DEST. A file at DEST is always complete.
download() {
  local url=$1 dest=$2 part=$2.part
  [ -f "$dest" ] && return 0
  # curl -C - fails on a file that is already complete, so check the size first.
  if [ ! -f "$part" ] || [ "$(file_size "$part")" != "$(remote_size "$url")" ]; then
    curl -fL --retry 5 --retry-delay 5 -C - -o "$part" "$url"
  fi
  mv "$part" "$dest"
}

fetch_and_extract() { # ARCHIVE_NAME MARKER
  local name=$1 marker=$2 archive=$WS/downloads/$1
  [ -f "$marker" ] && return 0
  mkdir -p "$WS/downloads" "$CARLA_DIR"
  download "$CARLA_BASE/$name" "$archive"
  log "extracting $name (takes a while)"
  if ! tar -xzf "$archive" -C "$CARLA_DIR"; then
    echo "Extracting failed. If the disk is not full, delete $archive and run again." >&2
    return 1
  fi
  touch "$marker"
  rm -f "$archive"
}

check_disk() {
  local need=0 free used=0 f
  [ -f "$CARLA_DIR/.installed" ] || need=$CARLA_GB
  if [ "$MAPS" = 1 ] && [ ! -f "$CARLA_DIR/.maps-installed" ]; then need=$((need + MAPS_GB)); fi
  [ "$need" -eq 0 ] && return 0
  mkdir -p "$WS"
  # Space already taken by a kept or partial archive counts towards the need.
  for f in "$WS"/downloads/*.tar.gz "$WS"/downloads/*.part; do
    used=$((used + $(file_size "$f") / 1073741824))
  done
  # So do half-extracted files: the rerun writes over them.
  if [ ! -f "$CARLA_DIR/.installed" ] && [ -d "$CARLA_DIR" ]; then
    used=$((used + $(du -sk "$CARLA_DIR" | awk '{print $1}') / 1048576))
  fi
  free=$(( $(free_gb "$WS") + used ))
  if [ "$free" -lt "$need" ]; then
    echo "Not enough disk space: need $need GB free in $WS, have $free GB." >&2
    return 1
  fi
}

carla_files() {
  check_disk
  fetch_and_extract CARLA_0.9.15.tar.gz "$CARLA_DIR/.installed"
  if [ "$MAPS" = 1 ]; then
    fetch_and_extract AdditionalMaps_0.9.15.tar.gz "$CARLA_DIR/.maps-installed"
  fi
}

# CARLA refuses to run as root.
carla_user() {
  local g
  id carla >/dev/null 2>&1 || useradd --create-home --shell /bin/bash carla
  for g in video render; do
    if getent group "$g" >/dev/null; then usermod -aG "$g" carla; fi
  done
  chown -R carla: "$CARLA_DIR"
}

# Make CARLA's `agents` package importable.
carla_agents_path() {
  local site
  site=$("$VENV/bin/python" -c 'import sysconfig; print(sysconfig.get_paths()["purelib"])')
  echo "$CARLA_DIR/PythonAPI/carla" > "$site/carla_agents.pth"
}

step_carla() {
  carla_files
  carla_user
  carla_agents_path
}
