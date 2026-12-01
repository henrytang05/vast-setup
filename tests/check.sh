#!/usr/bin/env bash
# Verify a set-up box. Run on the box: bash tests/check.sh
VENV=${VENV:-/workspace/venv}
FAILS=0
check() { # check "name" cmd...
  local name=$1 out; shift
  if out=$("$@" 2>&1); then echo "ok   $name"
  else echo "FAIL $name"; echo "$out" | tail -n 5; FAILS=$((FAILS+1)); fi
}
py() { "$VENV/bin/python" -c "$1"; }

check "python 3.10" py 'import sys; assert sys.version_info[:2] == (3, 10), sys.version'
check "torch uses the GPU" py 'import torch; assert torch.cuda.is_available(); x = torch.rand(512, 512, device="cuda"); (x @ x).sum().item(); print(torch.__version__)'
check "python modules" py 'import carla, numpy, networkx, shapely, pygame, cv2, PIL, matplotlib, future; assert numpy.__version__.startswith("1."), numpy.__version__'
check "carla agents" py 'from agents.navigation.global_route_planner import GlobalRoutePlanner'

for c in "nvim --version" "tmux -V" "zsh --version" "sesh --version" "gum --version" \
         "fzf --version" "starship --version" "atuin --version" "eza --version"; do
  check "${c%% *}" $c
done

check "tmux panes start zsh" bash -c '
  t=(tmux)
  if ! tmux has-session 2>/dev/null; then
    # No server: try a private one with the shell a new login gets (this one may predate chsh).
    export SHELL=$(getent passwd "$(id -un)" | cut -d: -f7)
    t=(tmux -L vast-check)
    "${t[@]}" -f ~/.tmux.conf new-session -d -s vast-check
    trap "tmux -L vast-check kill-server" EXIT
  fi
  "${t[@]}" show -gv default-command | grep -q "zsh$"'

# CARLA: leave a server that is already running alone.
started=0
if [ -z "$(ss -Hltn 'sport = :2000')" ] && ! pgrep -u carla -f CarlaUE4 >/dev/null 2>&1; then
  carla-server > /tmp/carla-check.log 2>&1 &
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
[ "$started" -eq 1 ] && { carla-server stop >/dev/null; tail -n 5 /tmp/carla-check.log; }

view_was_up=$(ss -Hltn 'sport = :6080')
check "desktop starts" carla-view
check "desktop ports are local only" bash -c '
  addrs=$(ss -Hltn "( sport = :5901 or sport = :6080 )" | awk "{print \$4}")
  [ -n "$addrs" ] && ! echo "$addrs" | grep -vE "^(127\.0\.0\.1|\[::1\]):"'
[ -z "$view_was_up" ] && carla-view stop >/dev/null

echo "failures: $FAILS"
[ "$FAILS" -eq 0 ]
