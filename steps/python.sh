# uv and the Python 3.10 environment.
TORCH_INDEX=https://download.pytorch.org/whl/cu128
CARLA_MODULES=(
  'carla==0.9.15' 'numpy<2' networkx shapely pygame
  opencv-python pillow matplotlib future
)

step_python() {
  if ! have uv; then
    curl -LsSf https://astral.sh/uv/install.sh | env UV_INSTALL_DIR=/usr/local/bin sh
  fi
  [ -x "$VENV/bin/python" ] || uv venv --python 3.10 --seed "$VENV"
  uv pip install --python "$VENV/bin/python" --index-url "$TORCH_INDEX" torch torchvision
  # numpy<2 is repeated on every run so nothing upgrades it.
  uv pip install --python "$VENV/bin/python" "${CARLA_MODULES[@]}"
}
