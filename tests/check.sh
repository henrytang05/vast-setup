#!/usr/bin/env bash
# Verify a set-up box. Run on the box: bash tests/check.sh
VENV=${VENV:-/workspace/venv}
. "$(dirname "$0")/check-common.sh"
py() { "$VENV/bin/python" -c "$1"; }

# CARLA 0.9.15: start it unless one is running, connect, stop it if we started it.
# Another CARLA (the course's 0.8.4) holding the port or still loading: skip, leave it alone.
server_check() {
  local started=0
  if pgrep -f /workspace/carla/ >/dev/null 2>&1; then
    :   # a 0.9.15 server is running or loading: check it
  elif [ -n "$(ss -Hltn 'sport = :2000')" ] || pgrep -f CarlaUE4 >/dev/null 2>&1; then
    echo "skip: port 2000 busy (another CARLA is running), server test skipped"
    return 0
  else
    carla-server > "$CHECK_LOG" 2>&1 &
    started=1
  fi
check "carla server answers, version 0.9.15" py '
import time, carla
end = time.time() + 120
while True:
    try:
        c = carla.Client("127.0.0.1", 2000); c.set_timeout(5)
        v = c.get_server_version(); c.get_world().get_map(); break
    except RuntimeError:
        if time.time() > end: raise
        time.sleep(3)
assert v == "0.9.15", v
'
if [ "$started" -eq 1 ]; then carla-server stop >/dev/null; tail -n 5 "$CHECK_LOG"; fi
}

if [ "${1:-}" = server ]; then server_check; exit 0; fi


check "python 3.10" py 'import sys; assert sys.version_info[:2] == (3, 10), sys.version'
check "torch uses the GPU" py 'import torch; assert torch.cuda.is_available(); x = torch.rand(512, 512, device="cuda"); (x @ x).sum().item(); print(torch.__version__)'
check "python modules" py 'import carla, numpy, networkx, shapely, pygame, cv2, PIL, matplotlib, future; assert numpy.__version__.startswith("1."), numpy.__version__'
check "carla agents" py 'from agents.navigation.global_route_planner import GlobalRoutePlanner'

common_checks

server_check

desktop_checks

echo "failures: $FAILS"
[ "$FAILS" -eq 0 ]
