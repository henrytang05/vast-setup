#!/usr/bin/env bash
# Verify the course environment. Run on the box as the course user: bash tests/check-course.sh
# "bash tests/check-course.sh smoke" runs only the simulator test.
. "$(dirname "$0")/check-common.sh"
SIM=$HOME/opt/CarlaSimulator
PY=$HOME/opt/py36/bin/python3

# Start the simulator without a window, drive one episode with the course client, stop it.
# A server already on port 2000 (carla's, or yours) is left alone and the test is skipped.
smoke_test() {
  if [ -n "$(ss -Hltn 'sport = :2000')" ]; then
    echo "skip: port 2000 busy (a CARLA server is running), simulator test skipped"
    return 0
  fi
  local pid i
  ( cd "$SIM" && DISPLAY= SDL_VIDEODRIVER=offscreen exec setsid ./CarlaUE4.sh \
      -carla-server -benchmark -fps=20 -ResX=320 -ResY=240 ) > "$CHECK_LOG" 2>&1 &
  pid=$!
  for i in $(seq 40); do [ -n "$(ss -Hltn 'sport = :2000')" ] && break; sleep 2; done
  check "course simulator drives a car (server + PythonClient)" bash -c '
    cd "$1/PythonClient" && timeout 60 "$2" client_example.py -a 2>&1 | grep -q "Vehicle at"' _ "$SIM" "$PY"
  kill -- -"$pid" 2>/dev/null || kill "$pid" 2>/dev/null || true
  wait "$pid" 2>/dev/null || true
}

if [ "${1:-}" = smoke ]; then smoke_test; exit 0; fi

# The guide's commands: python3 (and python, pip) are Python 3.6, in a login shell.
check "python3 is 3.6" bash -c '[[ "$(zsh -lic "python3 --version" 2>&1 | tail -n 1)" == "Python 3.6."* ]]'
check "python is 3.6" bash -c '[[ "$(zsh -lic "python --version" 2>&1 | tail -n 1)" == "Python 3.6."* ]]'
check "pip is for 3.6" bash -c 'zsh -lic "pip --version" 2>&1 | tail -n 1 | grep -q "python 3.6"'
# A tmux server started from a course login has Python 3.6 first on PATH; the
# plugins (tmux-which-key needs 3.7+) must still load.
check "tmux config loads with Python 3.6 first on PATH" bash -c '
  t=(tmux -L vast-py36-check); trap "${t[*]} kill-server 2>/dev/null" EXIT
  PATH=$HOME/opt/py36/bin:$PATH "${t[@]}" -f /dev/null new-session -d
  "${t[@]}" source-file ~/.tmux.conf'
check "client modules" "$PY" -c 'import numpy, scipy, matplotlib, pygame, PIL, google.protobuf, future'
check "simulator installed" test -f "$SIM/.installed"

common_checks
smoke_test
desktop_checks

echo "failures: $FAILS"
[ "$FAILS" -eq 0 ]
