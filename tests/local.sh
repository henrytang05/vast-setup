#!/usr/bin/env bash
# Tests that run on any machine: bash tests/local.sh
cd "$(dirname "$0")/.." || exit 1
ROOT=$PWD
FAILS=0
check() { # check "name" cmd...
  local name=$1; shift
  if "$@" >/dev/null 2>&1; then echo "ok   $name"; else echo "FAIL $name"; FAILS=$((FAILS+1)); fi
}
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT

for f in setup.sh setup-course.sh steps/*.sh bin/* tests/*.sh; do
  [ -e "$f" ] && check "syntax $f" bash -n "$f"
done

# --- lib
check "lib exists" test -f steps/lib.sh
lib() { ( set -euo pipefail; . "$ROOT/steps/lib.sh"; "$@" ); }

echo new > "$T/src"
check "install_config creates missing file" lib install_config "$T/src" "$T/a/dest"
check "install_config content" cmp "$T/src" "$T/a/dest"
lib install_config "$T/src" "$T/a/dest" >/dev/null 2>&1
check "identical file makes no backup" test ! -e "$T/a/dest.bak"
echo original > "$T/dest2"
lib install_config "$T/src" "$T/dest2" >/dev/null 2>&1
check "differing file is replaced" cmp "$T/src" "$T/dest2"
echo newer > "$T/src"
lib install_config "$T/src" "$T/dest2" >/dev/null 2>&1
check "backup keeps the first original" grep -qx original "$T/dest2.bak"

step_boom() { false; echo unreachable; }
out=$( ( set -euo pipefail; . steps/lib.sh; run_steps boom ) 2>&1 ); rc=$?
check "failing step exits non-zero" test "$rc" -ne 0
check "failing step is named" grep -q "FAILED in step: boom" <<<"$out"
check "failing step stops at the error" bash -c '! grep -q unreachable <<<"$1"' _ "$out"

check "fmt_secs under a minute" test "$(lib fmt_secs 4)" = 4s
check "fmt_secs over a minute" test "$(lib fmt_secs 75)" = 1m15s
step_a() { :; }; step_b() { :; }
out=$( ( set -euo pipefail; . steps/lib.sh; run_steps a b ) 2>&1 )
check "header shows step number" grep -q "\[2/2\] b" <<<"$out"
check "summary lists each step" bash -c 'grep -qE "^  a +0s" <<<"$1" && grep -qE "^  b +0s" <<<"$1"' _ "$out"
check "summary has a total" grep -qE "^  total +0s" <<<"$out"
check "no color codes when not a terminal" bash -c '! grep -q $'"'"'\e'"'"' <<<"$1"' _ "$out"
out=$( ( set -euo pipefail; . steps/lib.sh; run_steps a boom ) 2>&1 )
check "failed run still prints the table" grep -qE "^  boom .*FAILED" <<<"$out"

# --- carla download/extract, with curl and df stubbed
check "carla step exists" test -f steps/carla.sh
mkdir -p "$T/stub" "$T/pkg"; echo x > "$T/pkg/CarlaUE4.sh"; tar -czf "$T/fake.tar.gz" -C "$T/pkg" CarlaUE4.sh
cat > "$T/stub/curl" <<'STUB'
#!/usr/bin/env bash
echo "$*" >> "$STUB_LOG"
if [ -n "${STUB_HTTP:-}" ]; then echo "curl: (22) The requested URL returned error: $STUB_HTTP" >&2; exit 22; fi
case " $* " in *" -sIL "*|*" -fsIL "*) echo "Content-Length: $(wc -c < "$STUB_TAR" | tr -d ' ')"; exit 0;; esac
out=; while [ $# -gt 0 ]; do [ "$1" = -o ] && out=$2; shift; done
cp "$STUB_TAR" "$out"
STUB
cat > "$T/stub/df" <<'STUB'
#!/usr/bin/env bash
echo "Filesystem 1024-blocks Used Available Capacity Mounted"
echo "x 1 1 $((STUB_FREE_GB * 1024 * 1024)) 1% /"
STUB
chmod +x "$T/stub/"*
fetch() { # fetch <free_gb> <maps 0|1>
  ( set -euo pipefail; export PATH="$T/stub:$PATH" STUB_FREE_GB=$1 STUB_LOG="$T/curl.log" STUB_TAR="$T/fake.tar.gz"
    WS="$T/ws" CARLA_DIR="$T/ws/carla" MAPS=$2
    . "$ROOT/steps/lib.sh"; . "$ROOT/steps/carla.sh"; carla_files )
}
: > "$T/curl.log"
out=$(fetch 10 0 2>&1); rc=$?
check "low disk exits non-zero" test "$rc" -ne 0
check "low disk states 40 GB" grep -q "40 GB" <<<"$out"
check "low disk downloads nothing" test ! -s "$T/curl.log"
out=$(fetch 45 1 2>&1)
check "with maps states 55 GB" grep -q "55 GB" <<<"$out"
mkdir -p "$T/ws/carla"; echo partial > "$T/ws/carla/CarlaUE4.sh"
fetch 100 0 >/dev/null 2>&1
check "no marker: extraction is redone" grep -qx x "$T/ws/carla/CarlaUE4.sh"
check "marker written" test -f "$T/ws/carla/.installed"
check "archive removed" test ! -e "$T/ws/downloads/CARLA_0.9.15.tar.gz"
: > "$T/curl.log"; fetch 1 0 >/dev/null 2>&1; rc=$?
check "marker present: succeeds on a full disk" test "$rc" -eq 0
check "marker present: no download" test ! -s "$T/curl.log"
fetch 100 1 >/dev/null 2>&1
check "maps marker written" test -f "$T/ws/carla/.maps-installed"
rm -rf "$T/ws"; mkdir -p "$T/ws/downloads"; cp "$T/fake.tar.gz" "$T/ws/downloads/CARLA_0.9.15.tar.gz.part"; : > "$T/curl.log"
fetch 100 0 >/dev/null 2>&1
check "complete .part is not requested again" bash -c '! grep -q -- "-C -" "$1"' _ "$T/curl.log"
check "complete .part gets installed" test -f "$T/ws/carla/.installed"
rm -rf "$T/ws"; mkdir -p "$T/ws/downloads"; head -c 20 "$T/fake.tar.gz" > "$T/ws/downloads/CARLA_0.9.15.tar.gz.part"; : > "$T/curl.log"
fetch 100 0 >/dev/null 2>&1
check "short .part is resumed" grep -q -- "-C -" "$T/curl.log"
rm -rf "$T/ws"; mkdir -p "$T/ws/downloads"; echo garbage > "$T/ws/downloads/CARLA_0.9.15.tar.gz"
fetch 100 0 >/dev/null 2>&1; rc=$?
check "bad archive fails" test "$rc" -ne 0
check "bad archive leaves no marker" test ! -e "$T/ws/carla/.installed"

printf '#!/bin/sh\necho "LISTEN 0 1 0.0.0.0:2000 0.0.0.0:*"\n' > "$T/stub/ss"; chmod +x "$T/stub/ss"
out=$(PATH="$T/stub:$PATH" bash bin/carla-server 2>&1); rc=$?
check "carla-server: already running exits 0" test "$rc" -eq 0
check "carla-server: says already running" grep -qi "already running" <<<"$out"

# --- zsh config on Linux vs macOS (needs zsh)
uvpy() { zsh -f -c 'unset UV_PYTHON; OSTYPE=$1; source config/zsh/exports.zsh; print -r -- "${UV_PYTHON:-unset}"' _ "$1"; }
check "UV_PYTHON unset on linux" test "$(uvpy linux-gnu)" = unset
check "UV_PYTHON kept on macOS" test "$(uvpy darwin25.0)" = 3.12
plugs() { HOME="$T/zh" zsh -f -c 'plug() { print -r -- "$1"; }; compinit() { :; }; autoload() { :; }; OSTYPE=$1; source config/zsh/.zshrc' _ "$1" 2>/dev/null; }
check "no clipboard plugin on linux" bash -c '! grep -q zsh-system-clipboard <<<"$1"' _ "$(plugs linux-gnu)"
check "clipboard plugin on macOS" grep -q zsh-system-clipboard <<<"$(plugs darwin25.0)"

# --- viewing commands, with ss stubbed
printf '#!/bin/sh\nexit 0\n' > "$T/stub/ss"
out=$(PATH="$T/stub:$PATH" bash bin/carla-stream 2>"$T/err"); rc=$?
check "carla-stream: no desktop exits non-zero" test "$rc" -ne 0
check "carla-stream: keeps stdout clean" test -z "$out"
check "carla-stream: explains on stderr" grep -q "carla-view" "$T/err"
printf '#!/bin/sh\necho "LISTEN 0 1 127.0.0.1:1 0.0.0.0:*"\n' > "$T/stub/ss"
printf '#!/bin/sh\necho started >> "%s"\n' "$T/started" > "$T/stub/setsid"; chmod +x "$T/stub/setsid"
out=$(PATH="$T/stub:$PATH" bash bin/carla-view 2>&1); rc=$?
check "carla-view: already running exits 0" test "$rc" -eq 0
check "carla-view: says already running" grep -qi "already running" <<<"$out"
check "carla-view: starts no second copy" test ! -e "$T/started"

# --- tmux setup survives a session left over from an interrupted run, with tmux stubbed
cat > "$T/stub/tmux" <<'STUB'
#!/usr/bin/env bash
case $1 in
  new-session) [ -e "$STUB_S" ] && { echo "duplicate session: vast-setup" >&2; exit 1; }; touch "$STUB_S" ;;
  kill-session) [ -e "$STUB_S" ] || exit 1; rm "$STUB_S" ;;
esac
STUB
chmod +x "$T/stub/tmux"; mkdir -p "$T/th/.tmux/plugins/tpm/.git" "$T/th/.tmux/plugins/tpm/bin"
printf '#!/bin/sh\nexit 0\n' > "$T/th/.tmux/plugins/tpm/bin/install_plugins"; chmod +x "$T/th/.tmux/plugins/tpm/bin/install_plugins"
touch "$T/leftover"
tmux_setup() { ( set -euo pipefail; export HOME="$T/th" PATH="$T/stub:$PATH" STUB_S="$T/leftover"; . "$ROOT/steps/lib.sh"; . "$ROOT/steps/shell.sh"; install_tmux_config ); }
# Not run through `check`: an `if` context would switch off set -e inside.
tmux_setup >/dev/null 2>&1; rc=$?
check "leftover tmux session does not break setup" test "$rc" -eq 0

# --- a rerun after interrupted extraction counts the half-extracted files as reusable
rm -rf "$T/ws"; mkdir -p "$T/ws/downloads" "$T/ws/carla"; cp "$T/fake.tar.gz" "$T/ws/downloads/CARLA_0.9.15.tar.gz"; echo partial > "$T/ws/carla/CarlaUE4.sh"
printf '#!/bin/sh\necho "$((14 * 1024 * 1024)) $2"\n' > "$T/stub/du"; chmod +x "$T/stub/du"
fetch 30 0 >/dev/null 2>&1; rc=$?
check "interrupted extraction: rerun is not blocked by disk check" test "$rc" -eq 0
rm "$T/stub/du"

# --- carla-server while CARLA is still loading (process exists, port not open yet)
printf '#!/bin/sh\nexit 0\n' > "$T/stub/ss"; printf '#!/bin/sh\necho 123\n' > "$T/stub/pgrep"; chmod +x "$T/stub/pgrep"
mkdir -p "$T/loading"; printf '#!/bin/sh\ntouch "%s"\n' "$T/second-copy" > "$T/loading/CarlaUE4.sh"; chmod +x "$T/loading/CarlaUE4.sh"
out=$(PATH="$T/stub:$PATH" CARLA_DIR="$T/loading" bash bin/carla-server 2>&1); rc=$?
check "carla-server: still loading exits 0" test "$rc" -eq 0
check "carla-server: still loading starts no second copy" test ! -e "$T/second-copy"
rm "$T/stub/pgrep"

# --- neovim config install
nvim_cfg() { ( set -euo pipefail; export HOME="$T/nh"; . "$ROOT/steps/lib.sh"; . "$ROOT/steps/nvim.sh"; install_nvim_config ); }
nvim_cfg >/dev/null 2>&1; rc=$?
check "nvim config installs" test "$rc" -eq 0
check "nvim config matches the repo" diff -r config/nvim "$T/nh/.config/nvim"
check "nvim plugin files present" test -f "$T/nh/.config/nvim/lua/plugins/essentials/QOL.lua"
nvim_cfg >/dev/null 2>&1
check "nvim rerun makes no backups" bash -c '[ -z "$(find "$1" -name "*.bak")" ]' _ "$T/nh"

# --- as_user runs step functions as ENV_USER in ENV_HOME, with runuser stubbed
printf '#!/usr/bin/env bash\necho "$2" > "%s"\nshift 3\nexec "$@"\n' "$T/runuser-user" > "$T/stub/runuser"; chmod +x "$T/stub/runuser"
mkdir -p "$T/ch"
user_run() { ( set -euo pipefail; export PATH="$T/stub:$PATH" ENV_USER=someone ENV_HOME="$T/ch" HOME="$T/roothome"; . "$ROOT/steps/lib.sh"; ROOT="$ROOT"; as_user "$@" ); }
check "as_user switches to ENV_USER" bash -c '[ "$(cat "$1")" = someone ]' _ "$(user_run true; echo "$T/runuser-user")"
check "as_user uses ENV_HOME" test "$(user_run printenv HOME)" = "$T/ch"
check "as_user passes ENV_USER on" test "$(user_run printenv ENV_USER)" = someone
check "as_user can call step functions" test "$(user_run fmt_secs 75)" = 1m15s
out=$(user_run false 2>&1); rc=$?
check "as_user passes failure through" test "$rc" -ne 0
check "no carla-specific helper left" bash -c '! grep -rnE "as_carla|own_by_carla|CARLA_USER|CARLA_HOME" steps setup.sh'
check "setup runs the user step before python" grep -q "STEPS=(system user python" setup.sh

# --- shared zsh config: each user's own Python
mkdir -p "$T/p1/opt/py36/bin" "$T/p2"; printf '#!/bin/sh\n' > "$T/p1/opt/py36/bin/python"; chmod +x "$T/p1/opt/py36/bin/python"
pypath() { HOME=$1 zsh -f -c 'source config/zsh/exports.zsh; print -r -- ${path[1]}'; }
check "py36 first on PATH when it exists" test "$(pypath "$T/p1")" = "$T/p1/opt/py36/bin"
check "no py36 on PATH when it is missing" bash -c '[[ "$(HOME=$1 zsh -f -c "source config/zsh/exports.zsh; print -r -- \$path[1]")" != */opt/py36/bin ]]' _ "$T/p2"
evals_err=$(HOME=$T/p2 zsh -f -c 'for c in zoxide fzf starship atuin; do eval "$c() { :; }"; done; source config/zsh/evals.zsh' 2>&1 >/dev/null); rc=$?
check "evals without a venv: exits 0" test "$rc" -eq 0
check "evals without a venv: no errors" test -z "$evals_err"
check "no py36 alias" bash -c '! grep -q py36 config/zsh/aliases.zsh'

# --- rust belongs to each user: stale /usr/local/bin links into carla's home go away
mkdir -p "$T/rb"; for b in cargo rustc rustup; do ln -sfn "/nonexistent/.cargo/bin/$b" "$T/rb/$b"; done; echo keep > "$T/rb/other"
( set -euo pipefail; . steps/lib.sh; . steps/nvim.sh; fix_rust_links "$T/rb" ) >/dev/null 2>&1
check "stale rust links removed" bash -c '! ls "$1"/cargo "$1"/rustc "$1"/rustup 2>/dev/null' _ "$T/rb"
check "other files kept" test -f "$T/rb/other"
check "tools installs btop" grep -q btop steps/tools.sh
check "check covers btop" grep -q '"btop --version"' tests/check-common.sh

# --- zsh config without VENV makes no venv link (course user)
mkdir -p "$T/zc/.local/share/zap/.git"
( set -euo pipefail; export HOME="$T/zc" VENV=; . steps/lib.sh; . steps/shell.sh; install_zsh_config ) >/dev/null 2>&1; rc=$?
check "zsh config without VENV installs" test "$rc" -eq 0
check "zsh config without VENV: no venv link" bash -c '[ ! -e "$1" ] && [ ! -L "$1" ]' _ "$T/zc/.venv/base/.venv"

# --- course simulator download, with curl and df stubbed
mkdir -p "$T/cpkg/CarlaSimulator"; echo x > "$T/cpkg/CarlaSimulator/CarlaUE4.sh"; echo numpy > "$T/cpkg/CarlaSimulator/requirements.txt"
tar -czf "$T/course.tar.gz" -C "$T/cpkg" CarlaSimulator
python3 -c 'import tarfile,io,sys
t=tarfile.open(sys.argv[1],"w:gz")
for n in ("CarlaSimulator/ok","../evil"):
    i=tarfile.TarInfo(n); i.size=1; t.addfile(i,io.BytesIO(b"x"))
t.close()' "$T/evil.tar.gz"
CURL_URL='https://d.example.net/a.tar.gz?Expires=1&Signature=SECRET~x&Key-Pair-Id=K'
course_fetch() { # course_fetch <free_gb> <url> [tarball]
  ( set -euo pipefail; export PATH="$T/stub:$PATH" STUB_FREE_GB=$1 STUB_LOG="$T/curl.log" STUB_TAR=${3:-$T/course.tar.gz}
    HOME="$T/course" COURSE_URL=$2
    . "$ROOT/steps/lib.sh"; . "$ROOT/steps/course.sh"; course_files )
}
: > "$T/curl.log"; out=$(course_fetch 100 '' 2>&1); rc=$?
check "course: no link and nothing installed fails" test "$rc" -ne 0
check "course: asks for the link" grep -qi "link" <<<"$out"
: > "$T/curl.log"; out=$(STUB_HTTP=403 course_fetch 100 "$CURL_URL" 2>&1); rc=$?
check "course: 403 fails" test "$rc" -ne 0
check "course: 403 says link expired" grep -q "link expired or wrong, copy a fresh one from the course page" <<<"$out"
check "course: 403 leaves no marker" test ! -e "$T/course/opt/CarlaSimulator/.installed"
rm -rf "$T/course"; : > "$T/curl.log"; out=$(course_fetch 5 "$CURL_URL" 2>&1); rc=$?
check "course: low disk fails" test "$rc" -ne 0
check "course: low disk states 10 GB" grep -q "10 GB" <<<"$out"
check "course: low disk downloads nothing" test ! -s "$T/curl.log"
rm -rf "$T/course"; : > "$T/curl.log"; out=$(course_fetch 100 "$CURL_URL" 2>&1); rc=$?
check "course: installs" test "$rc" -eq 0
check "course: curl got the exact link" grep -qF -- "$CURL_URL" "$T/curl.log"
check "course: link signature never printed" bash -c '! grep -q SECRET <<<"$1"' _ "$out"
check "course: host is shown" grep -q "d.example.net" <<<"$out"
check "course: marker written" test -f "$T/course/opt/CarlaSimulator/.installed"
check "course: simulator extracted" test -f "$T/course/opt/CarlaSimulator/CarlaUE4.sh"
check "course: archive removed" bash -c '! ls "$1"/opt/CarlaUE4Ubuntu.tar.gz* 2>/dev/null' _ "$T/course"
: > "$T/curl.log"; course_fetch 100 '' >/dev/null 2>&1; rc=$?
check "course: rerun needs no link" test "$rc" -eq 0
check "course: rerun downloads nothing" test ! -s "$T/curl.log"
rm -rf "$T/course" "$T/evil"; out=$(course_fetch 100 "$CURL_URL" "$T/evil.tar.gz" 2>&1); rc=$?
check "course: archive with ../ refused" test "$rc" -ne 0
check "course: nothing written outside" test ! -e "$T/evil"
check "course: refused archive leaves no marker" test ! -e "$T/course/opt/CarlaSimulator/.installed"
rm -rf "$T/course"; mkdir -p "$T/course/opt"; cp "$T/course.tar.gz" "$T/course/opt/CarlaUE4Ubuntu.tar.gz.part"; : > "$T/curl.log"
course_fetch 100 "$CURL_URL" >/dev/null 2>&1
check "course: complete .part not requested again" bash -c '! grep -q -- "-C -" "$1"' _ "$T/curl.log"
check "course: complete .part installed" test -f "$T/course/opt/CarlaSimulator/.installed"
rm -rf "$T/course"; mkdir -p "$T/course/opt/CarlaSimulator"; echo half > "$T/course/opt/CarlaSimulator/CarlaUE4.sh"; touch "$T/course/opt/.course-extracting"
course_fetch 100 "$CURL_URL" >/dev/null 2>&1
check "course: half extraction is redone" grep -qx x "$T/course/opt/CarlaSimulator/CarlaUE4.sh"
check "course: extraction marker cleared" test ! -e "$T/course/opt/.course-extracting"
rm -rf "$T/course"; mkdir -p "$T/course/opt/CarlaSimulator/PythonClient"; echo mine > "$T/course/opt/CarlaSimulator/PythonClient/assignment.py"
out=$(course_fetch 100 "$CURL_URL" 2>&1); rc=$?
check "course: hand-made simulator folder: stops" test "$rc" -ne 0
check "course: hand-made simulator folder: kept" grep -qx mine "$T/course/opt/CarlaSimulator/PythonClient/assignment.py"
check "course: hand-made simulator folder: says so" grep -q "CarlaSimulator" <<<"$out"
check "url_host gives only the host" test "$( . steps/lib.sh; . steps/course.sh; url_host 'https://a.b.c/x?y=z' )" = a.b.c

# --- setup-course.sh and its check
check "setup-course.sh exists" test -x setup-course.sh
check "setup-course step order" grep -q "STEPS=(system user tools nvim shell desktop course_python course_carla course_check)" setup-course.sh
check "setup-course targets the course user" grep -q "ENV_USER=course" setup-course.sh
bash setup-course.sh a b >/dev/null 2>&1; rc=$?
check "setup-course: two arguments is a usage error" test "$rc" -eq 2
check "check scripts share the common checks" bash -c 'grep -q check-common.sh tests/check.sh && grep -q check-common.sh tests/check-course.sh'
printf '#!/bin/sh\necho "LISTEN 0 1 0.0.0.0:2000 0.0.0.0:*"\n' > "$T/stub/ss"; chmod +x "$T/stub/ss"
mkdir -p "$T/ck/opt/CarlaSimulator"; printf '#!/bin/sh\ntouch "%s"\n' "$T/smoke-started" > "$T/ck/opt/CarlaSimulator/CarlaUE4.sh"; chmod +x "$T/ck/opt/CarlaSimulator/CarlaUE4.sh"
out=$(HOME="$T/ck" PATH="$T/stub:$PATH" bash tests/check-course.sh smoke 2>&1)
check "course smoke test: busy port is skipped" grep -q "skip: port 2000 busy" <<<"$out"
check "course smoke test: busy port starts nothing" test ! -e "$T/smoke-started"

# --- course login hint: windowed CARLA needs -vulkan on the VNC desktop
hint() { ( set -euo pipefail; export HOME="$T/vh" ROOT="$ROOT"; . steps/lib.sh; . steps/course.sh; course_vulkan_hint ) >/dev/null 2>&1; }
hint; hint
check "vulkan hint installed in zsh login file" grep -q -- "-vulkan" "$T/vh/.config/zsh/.zlogin"
check "vulkan hint rerun makes no backup" test ! -e "$T/vh/.config/zsh/.zlogin.bak"

check "course hint: mentions vglrun" grep -q vglrun "$T/vh/.config/zsh/.zlogin"

# --- VirtualGL: GPU OpenGL on the VNC desktop
check "vglrun default: zsh sets VGL_DISPLAY=egl" test "$(env -u VGL_DISPLAY HOME=$T zsh -f -c 'source config/zshenv; print -r -- $VGL_DISPLAY')" = egl
check "vglrun default: keeps a VGL_DISPLAY already set" test "$(VGL_DISPLAY=:0 HOME=$T zsh -f -c 'source config/zshenv; print -r -- $VGL_DISPLAY')" = :0
mkdir -p "$T/vgl/stub"
printf '#!/bin/sh\ncat "%s" 2>/dev/null\n' "$T/vgl/installed" > "$T/vgl/stub/dpkg-query"
printf '#!/bin/sh\necho "curl $*" >> "%s"\nwhile [ $# -gt 0 ]; do [ "$1" = -o ] && echo deb > "$2"; shift; done\n' "$T/vgl/log" > "$T/vgl/stub/curl"
printf '#!/bin/sh\necho "apt-get $*" >> "%s"\n' "$T/vgl/log" > "$T/vgl/stub/apt-get"
chmod +x "$T/vgl/stub/"*
vgl() { ( set -euo pipefail; export PATH="$T/vgl/stub:$PATH" TMPDIR="$T/vgl"; . steps/lib.sh; . steps/system.sh; . steps/desktop.sh; vgl_install ) >/dev/null 2>&1; }
vgl
check "virtualgl: installs the release .deb" grep -q "apt-get .*virtualgl_3.1.5_amd64.deb" "$T/vgl/log"
check "virtualgl: removes the .deb after" bash -c '! ls "$1"/*.deb' _ "$T/vgl"
echo 3.1.5-20260814 > "$T/vgl/installed"; : > "$T/vgl/log"
vgl
check "virtualgl: rerun downloads nothing" test ! -s "$T/vgl/log"

# --- each user has their own Hugging Face cache
check "hf cache: carla keeps /workspace/.hf_home" test "$( ENV_USER=carla WS=/workspace; . steps/lib.sh; hf_home_dir )" = /workspace/.hf_home
check "hf cache: course gets its own" test "$( ENV_USER=course WS=/workspace; . steps/lib.sh; hf_home_dir )" = /workspace/.hf_home-course
check "hf cache: zsh for carla" test "$(env -u HF_HOME USER=carla HOME=$T zsh -f -c 'source config/zshenv; print -r -- $HF_HOME')" = /workspace/.hf_home
check "hf cache: zsh for course, even with vast's HF_HOME set" test "$(HF_HOME=/workspace/.hf_home USER=course HOME=$T zsh -f -c 'source config/zshenv; print -r -- $HF_HOME')" = /workspace/.hf_home-course
check "user step uses hf_home_dir" bash -c '! grep -q "\$WS/.hf_home\"" steps/user.sh && grep -q hf_home_dir steps/user.sh'

# --- the repo must be readable by the target user (not in /root)
printf '#!/bin/sh\nexit 1\n' > "$T/stub/runuser"; chmod +x "$T/stub/runuser"
out=$( ( set -euo pipefail; export PATH="$T/stub:$PATH"; ROOT=/root/vast-setup; . steps/lib.sh; check_repo_readable ) 2>&1 ); rc=$?
check "unreadable repo: stops" test "$rc" -ne 0
check "unreadable repo: says to use /workspace" grep -q "/workspace" <<<"$out"
printf '#!/bin/sh\nexit 0\n' > "$T/stub/runuser"
( set -euo pipefail; export PATH="$T/stub:$PATH"; ROOT=$PWD; . steps/lib.sh; check_repo_readable ) >/dev/null 2>&1; rc=$?
check "readable repo: passes" test "$rc" -eq 0
check "both scripts check the repo first" bash -c 'grep -q check_repo_readable setup.sh && grep -q check_repo_readable setup-course.sh'

# --- carla server check: another CARLA (e.g. the course's 0.8.4) on port 2000 is skipped, not failed
printf '#!/bin/sh\necho "LISTEN 0 1 0.0.0.0:2000 0.0.0.0:*"\n' > "$T/stub/ss"
printf '#!/bin/sh\ncase "$*" in *workspace/carla*) exit 1;; *) echo "123 /home/course/opt/CarlaSimulator/CarlaUE4/Binaries/Linux/CarlaUE4"; exit 0;; esac\n' > "$T/stub/pgrep"; chmod +x "$T/stub/pgrep"
printf '#!/bin/sh\ntouch "%s"\n' "$T/cs-started" > "$T/stub/carla-server"; chmod +x "$T/stub/carla-server"
out=$(PATH="$T/stub:$PATH" VENV="$T/novenv" bash tests/check.sh server 2>&1); rc=$?
check "carla check: other CARLA on port 2000 is skipped" grep -q "skip: port 2000 busy" <<<"$out"
check "carla check: other CARLA: no FAIL" bash -c '! grep -q "^FAIL" <<<"$1"' _ "$out"
check "carla check: other CARLA: starts nothing" test ! -e "$T/cs-started"
rm -f "$T/stub/pgrep" "$T/stub/carla-server"

check "no history, caches or backups tracked" bash -c '! git ls-files | grep -E "zsh_history|zcompdump|\.bak"'

echo "failures: $FAILS"
[ "$FAILS" -eq 0 ]
