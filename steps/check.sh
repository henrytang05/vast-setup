# Verify the finished setup, as carla.
run_check() { VENV="$VENV" bash "$ROOT/tests/check.sh"; }
step_check() { as_user run_check; }
