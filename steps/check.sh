# Verify the finished setup, as carla.
run_check() { VENV="$VENV" bash "$ROOT/tests/check.sh"; }
step_check() { as_user run_check; }

# Verify the course environment, as course.
run_course_check() { bash "$ROOT/tests/check-course.sh"; }
step_course_check() { as_user run_course_check; }
