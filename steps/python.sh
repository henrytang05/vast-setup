# uv and the Python 3.10 environment.
TORCH_INDEX=https://download.pytorch.org/whl/cu128
CARLA_MODULES=(
  'carla==0.9.15' 'numpy<2' networkx shapely pygame
  opencv-python pillow matplotlib future
)

# Runs as carla: the venv and the Python it uses belong to carla.
python_env() {
  # --allow-existing: root made the empty folder, since carla cannot write to $WS.
  [ -x "$VENV/bin/python" ] || uv venv --allow-existing --python 3.10 --seed "$VENV"
  uv pip install --python "$VENV/bin/python" --index-url "$TORCH_INDEX" torch torchvision
  # numpy<2 is repeated on every run so nothing upgrades it.
  uv pip install --python "$VENV/bin/python" "${CARLA_MODULES[@]}"
}

step_python() {
  if ! have uv; then
    curl -LsSf https://astral.sh/uv/install.sh | env UV_INSTALL_DIR=/usr/local/bin sh
  fi
  # A venv from an older, root-only setup uses root's Python, which carla cannot read.
  if [ -e "$VENV" ] && [ "$(stat -c %U "$VENV")" != "$CARLA_USER" ]; then
    log "recreating $VENV for $CARLA_USER"
    rm -rf "$VENV"
  fi
  install -d -o "$CARLA_USER" -g "$CARLA_USER" "$VENV"
  as_carla python_env
}
