#!/usr/bin/env bash
# Verify a set-up box. Run on the box: bash tests/check.sh
VENV=${VENV:-/workspace/venv}
. "$(dirname "$0")/check-common.sh"
py() { "$VENV/bin/python" -c "$1"; }

check "python 3.10" py 'import sys; assert sys.version_info[:2] == (3, 10), sys.version'
check "torch uses the GPU" py 'import torch; assert torch.cuda.is_available(); x = torch.rand(512, 512, device="cuda"); (x @ x).sum().item(); print(torch.__version__)'
check "python modules" py 'import carla, numpy, networkx, shapely, pygame, cv2, PIL, matplotlib, future; assert numpy.__version__.startswith("1."), numpy.__version__'
check "carla agents" py 'from agents.navigation.global_route_planner import GlobalRoutePlanner'

common_checks

# CARLA: leave a server that is already running alone.
started=0
if [ -z "$(ss -Hltn 'sport = :2000')" ] && ! pgrep -u carla -f CarlaUE4 >/dev/null 2>&1; then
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
[ "$started" -eq 1 ] && { carla-server stop >/dev/null; tail -n 5 "$CHECK_LOG"; }

desktop_checks

echo "failures: $FAILS"
[ "$FAILS" -eq 0 ]
