# CARLA 0.9.15 server.
CARLA_BASE=https://carla-releases.s3.us-east-005.backblazeb2.com/Linux
CARLA_GB=40   # archive plus extracted files, with headroom
MAPS_GB=15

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


# Make CARLA's `agents` package importable.
carla_agents_path() {
  local site
  site=$("$VENV/bin/python" -c 'import sysconfig; print(sysconfig.get_paths()["purelib"])')
  echo "$CARLA_DIR/PythonAPI/carla" > "$site/carla_agents.pth"
}

step_carla() {
  carla_files
  own_by "$CARLA_DIR"
  as_user carla_agents_path
}
