# Checks both environments share: the check helper, command line tools, tmux,
# Neovim and the desktop. Sourced by tests/check.sh and tests/check-course.sh.
FAILS=0
CHECK_LOG=/tmp/carla-check-$(id -un).log
check() { # check "name" cmd...
  local name=$1 out; shift
  if out=$("$@" 2>&1); then echo "ok   $name"
  else echo "FAIL $name"; echo "$out" | tail -n 5; FAILS=$((FAILS+1)); fi
}

common_checks() {
for c in "nvim --version" "tmux -V" "zsh --version" "sesh --version" "gum --version" \
         "fzf --version" "starship --version" "atuin --version" "eza --version" "btop --version"; do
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

# Neovim with the user's config
for c in rg fd lazygit tree-sitter npm cargo fortune cowsay; do
  check "nvim needs $c" bash -c 'PATH=$PATH:/usr/games:$HOME/.cargo/bin; command -v "$1"' _ "$c"
done
check "tree-sitter runs" tree-sitter --version
check "nvim starts with the config, no errors" bash -c '
  out=$(timeout 120 nvim --headless "+lua vim.wait(3000)" "+lua io.stdout:write([[CONFIG_LOADED=]] .. tostring(package.loaded[ [[config.lazy]] ] ~= nil) .. [[\n]])" "+messages" +qa 2>&1)
  echo "$out"
  grep -q "CONFIG_LOADED=true" <<<"$out" && ! grep -qE "E[0-9]+:|Error|stack traceback" <<<"$out"'
check "nvim plugins installed" bash -c '
  out=$(timeout 120 nvim --headless "+lua local m, n = {}, 0 for _, p in ipairs(require([[lazy]]).plugins()) do n = n + 1 if not p._.installed then m[#m + 1] = p.name end end io.stdout:write([[PLUGINS=]] .. n .. [[ MISSING=]] .. #m .. [[ ]] .. table.concat(m, [[ ]]) .. [[\n]])" +qa 2>&1)
  echo "$out" | tail -n 3
  grep -qE "PLUGINS=[1-9][0-9]+ MISSING=0" <<<"$out"'
}

desktop_checks() {
view_was_up=$(ss -Hltn 'sport = :6080')
check "desktop starts" carla-view
check "desktop ports are local only" bash -c '
  addrs=$(ss -Hltn "( sport = :5901 or sport = :6080 )" | awk "{print \$4}")
  [ -n "$addrs" ] && ! echo "$addrs" | grep -vE "^(127\.0\.0\.1|\[::1\]):"'
check "desktop OpenGL on the GPU with vglrun" bash -c '
  out=$(zsh -c "vglrun glxinfo -B" 2>&1); echo "$out" | grep renderer
  grep -q "renderer string: NVIDIA" <<<"$out"'
[ -z "$view_was_up" ] && carla-view stop >/dev/null
}
