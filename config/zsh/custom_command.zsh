loading() {
 while true
do
   for FG in '1;31m' '1;32m' '1;33m' '1;34m' '1;35m' '1;36m'
   do
          printf "$(echo -en "\033[${FG}")[%60s] 0\045\r" " "
          for ((i=1;i<=10;i++)) {
         sleep 0.15
         printf "$(echo -en "\033[${FG}")[%60s] $((i*10))\045\r" " "
         printf "$(echo -en "\033[${FG}")[%$((i*6))s\r" " " | tr ' ' '#'
          }
          echo -e "\n"
   done
done;
}

fancy-ctrl-z () {
  if [[ $#BUFFER -eq 0 ]]; then
    BUFFER="fg"
    zle accept-line
  else
    zle push-input
    zle clear-screen
  fi
}
zle -N fancy-ctrl-z
bindkey '^Z' fancy-ctrl-z

stfu () {
    eval "$(thefuck --alias)"
    alias fucku="fuck --yeah"
}

cdl () {
    cd $1 && eza -lAF --icons=always --group-directories-first --git
}

gimmeh (){
    mkdir $1 && cd $1
}

mf () {
    mv $(find . -maxdepth 1 -type f) $1
}

yolo () {
    git add .
    git commit -m "$(curl -s https://whatthecommit.com/index.txt)"
}

mfeh() {
    feh --auto-zoom --bg-fill $1
}

wifi-show() {
    nmcli device wifi show-password
}

take_git() {
  if [ -z "$1" ]; then
    echo "Usage: take_git <git_url>"
    return 1
  fi

  repo_name=$(basename "$1" .git)
  
  # Clone the repository
  git clone "$1" || return 1
  
  # Change directory into the repository
  cd "$repo_name" || return 1
  
  echo "Now in $(pwd)"
}

function y() {
    local tmp="$(mktemp -t "yazi-cwd.XXXXXX")" cwd
    yazi "$@" --cwd-file="$tmp"
    if cwd="$(command cat -- "$tmp")" && [ -n "$cwd" ] && [ "$cwd" != "$PWD" ]; then
        builtin cd -- "$cwd"
    fi
    rm -f -- "$tmp"
}

please() {
  if [[ $# -eq 0 ]]; then
    # No arguments -> run previous command with sudo
    eval "sudo $(fc -ln -1)"
  else
    # With arguments -> run normally with sudo
    command sudo "$@"
  fi
}

summon() {
    if [ -z "$1" ]; then
        echo "Usage: summon <git-url>"
        return 1
    fi

    repo_url="$1"

    # Extract repo name from URL
    repo_name=$(basename -s .git "$repo_url")

    git clone "$repo_url" || return 1
    cd "$repo_name" || return 1
}



# Natural Language Terminal
export NL_MODEL="qwen3.5:9b"
export NL_API="http://localhost:11434/api/chat"
: ${NL_VERIFY:=1}          # 0 = off, 1 = fix only when the linter finds bad flags/commands, 2 = always review with docs
: ${NL_MAX_FIX:=2}         # max fix rounds
: ${NL_DOC_CHARS:=3000}    # max doc characters per command fed to the model

# Conversation history lives in the current interactive zsh session.
typeset -g NL_HISTORY='[]'

# Commands that only read. Anything not listed here => confirm before running.
typeset -gA _NL_READ_CMDS
for _c in ls cat head tail less more grep egrep fgrep rg ag ack wc sort uniq cut tr \
    column paste nl fold rev sed awk du df stat file which whence where type pwd \
    echo printf date cal uptime whoami id groups uname sw_vers hostname ps pgrep \
    lsof printenv history man tldr tree bat eza exa jq yq diff cmp comm md5 shasum \
    base64 xxd hexdump od strings otool nm mdfind mdls find fd ping dig nslookup \
    host ifconfig netstat curl realpath dirname basename readlink \
    fzf top vm_stat sysctl system_profiler pmset log tput sleep true false test \
    git brew npm pnpm yarn pip pip3 docker kubectl defaults launchctl diskutil \
    networksetup xargs time nohup command builtin; do
    _NL_READ_CMDS[$_c]=1
done
unset _c

# Read-only subcommands for multi-purpose tools.
typeset -gA _NL_READ_SUB=(
    git        'status log diff show branch blame ls-files ls-tree grep rev-parse describe shortlog reflog remote tag config stash-list whatchanged cat-file'
    brew       'list ls info search outdated deps uses leaves config doctor --prefix --cellar desc home'
    npm        'ls list view info outdated search root prefix config-get audit'
    pnpm       'ls list outdated why audit'
    yarn       'list info why outdated'
    pip        'list show freeze search check'
    pip3       'list show freeze search check'
    docker     'ps images logs inspect version info stats top port history'
    kubectl    'get describe logs top explain version config-view api-resources'
    defaults   'read read-type domains find'
    launchctl  'list print blame'
    diskutil   'list info'
    networksetup '-listallnetworkservices -getinfo -getdnsservers -listallhardwareports -getairportnetwork'
    log        'show stream'
)

# Return 0 if the command looks read-only, 1 if it may write/modify anything.
_nl_is_readonly() {
    setopt localoptions extendedglob
    local cmd="$1"

    # Command substitution / subshell tricks / eval => be safe.
    [[ "$cmd" == *'`'* || "$cmd" == *'<('* ]] && return 1
    # $(...) is fine if every (non-nested) substitution is itself read-only.
    local sub_cmd tmp=$cmd
    while [[ $tmp =~ '\$\(([^()]*)\)' ]]; do
        sub_cmd=${match[1]}
        _nl_is_readonly "$sub_cmd" || return 1
        tmp=${tmp/"\$($sub_cmd)"/X}
    done
    [[ $tmp == *'$('* ]] && return 1
    cmd=$tmp
    local -a w; w=(${(z)cmd})
    local i=1 n=${#w} tok prev expect_cmd=1 c sub rest

    while (( i <= n )); do
        tok=${w[i]}
        case $tok in
            '|'|'||'|'&&'|';'|'|&'|'&'|'('|')'|'{'|'}')
                expect_cmd=1; (( i++ )); continue ;;
            # Output redirection: only allow /dev/null and fd dupes (2>&1).
            '>'|'>>'|'>|'|'&>'|'&>>'|'>&'|[0-9]'>'|[0-9]'>>'|[0-9]'>&'|[0-9]'>|')
                if [[ $tok == *'>&' && ${w[i+1]} == ([0-9]##|-) ]]; then (( i += 2 )); continue; fi
                [[ ${w[i+1]} == /dev/null ]] || return 1
                (( i += 2 )); continue ;;
            '<'|'<<'|'<<<') (( i += 2 )); continue ;;
        esac

        if (( expect_cmd )); then
            # Skip env assignments like FOO=bar cmd
            if [[ $tok == [A-Za-z_][A-Za-z0-9_]#=* ]]; then (( i++ )); continue; fi
            c=${${tok#\\}:t}
            [[ -n ${_NL_READ_CMDS[$c]} ]] || return 1

            case $c in
                time|nohup|command|builtin) (( i++ )); continue ;;  # wrapper: next word is the command
                xargs)
                    (( i++ ))
                    while (( i <= n )) && [[ ${w[i]} == -* ]]; do
                        [[ ${w[i]} == -[IJLnPsE] ]] && (( i++ ))
                        (( i++ ))
                    done
                    continue ;;   # expect_cmd still 1
            esac

            # Subcommand check
            if [[ -n ${_NL_READ_SUB[$c]} ]]; then
                sub=${w[i+1]}
                # git -C dir / brew --repo etc: skip leading global flags with args
                local j=$(( i + 1 ))
                while [[ ${w[j]} == -* && -z ${${=_NL_READ_SUB[$c]}[(r)${w[j]}]} ]]; do
                    [[ ${w[j]} == (-C|-c|--git-dir|--work-tree|-n|--namespace|--context) ]] && (( j++ ))
                    (( j++ ))
                done
                sub=${w[j]}
                [[ -n ${${=_NL_READ_SUB[$c]}[(r)$sub]} ]] || return 1
                # A few "read" subcommands have writing forms.
                rest=" ${(j: :)w[j+1,n]} "
                case "$c $sub" in
                    'git branch'|'git tag')
                        [[ $rest == *' '(-d|-D|-m|-M|-f|--delete|--move|--force)' '* || $rest == ' '[[:alnum:]]* ]] && return 1 ;;
                    'git remote')
                        [[ $rest == *' '(add|remove|rm|rename|set-url|prune)' '* ]] && return 1 ;;
                    'git config')
                        [[ $rest == *' '(--get|--get-all|--list|-l)' '* ]] || return 1 ;;
                esac
            fi

            # Flags that turn a reader into a writer (checked on this pipeline segment only).
            rest=" ${(j: :)w[i+1,n]} "
            rest=${rest%%' '(\||\&\&|\;|\|\|)' '*}' '
            case $c in
                find|fd)
                    [[ $rest == *' '(-delete|-ok|-okdir|-fprint|-fls)' '* ]] && return 1
                    # -exec/-x is fine when the command it runs is read-only (e.g. -exec wc -l {} +)
                    local -a rw; rw=(${(z)rest}); local k
                    for (( k = 1; k <= ${#rw}; k++ )); do
                        if [[ ${rw[k]} == (-exec|-execdir|-x|-X|--exec|--exec-batch) ]]; then
                            [[ -n ${_NL_READ_CMDS[${rw[k+1]:t}]} && ${rw[k+1]:t} != (xargs|time|nohup|command|builtin|find|fd|git|brew|npm|pnpm|yarn|pip|pip3|docker|kubectl|defaults|launchctl|diskutil|networksetup|log|sed|sort|curl) ]] || return 1
                        fi
                    done ;;
                sed)   [[ $rest == *' '(-i|--in-place)* || $rest == *'w '* ]] && return 1 ;;
                awk)   [[ $rest == *(system|'print >'|'printf >'|'print>')* ]] && return 1 ;;
                sort)  [[ $rest == *' '-o* ]] && return 1 ;;
                curl)  [[ $rest == *' '(-o|-O|--output|--remote-name|-X|--request|-d|--data*|-F|--form|-T|--upload-file)(' '|=)* ]] && return 1 ;;
                sysctl) [[ $rest == *=* || $rest == *' '-w' '* ]] && return 1 ;;
                top)   [[ $rest == *' '-l* ]] || return 1 ;;
                pmset) [[ $rest == ' '-g* ]] || return 1 ;;
                ping)  [[ $rest == *' '-c* ]] || return 1 ;;
            esac
            expect_cmd=0
        fi
        (( i++ ))
    done
    return 0
}

# Extract the command names used in a command line (for doc lookup).
_nl_commands_in() {
    setopt localoptions extendedglob
    local -a w out; w=(${(z)1})
    local i=1 n=${#w} expect=1 tok
    while (( i <= n )); do
        tok=${w[i]}
        case $tok in
            '|'|'||'|'&&'|';'|'|&'|'&'|'('|'{') expect=1 ;;
            *)
                if (( expect )) && [[ $tok != [A-Za-z_][A-Za-z0-9_]#=* && $tok != *'>'* ]]; then
                    case $tok in
                        sudo|time|nohup|command|builtin|env|xargs) ;;
                        *)
                            # include subcommand for git/brew/docker/... (git-log man page etc.)
                            if [[ -n ${_NL_READ_SUB[$tok]} || $tok == (git|brew|docker|kubectl|npm) ]] && [[ ${w[i+1]} != -* ]]; then
                                out+=("$tok ${w[i+1]}")
                            else
                                out+=("$tok")
                            fi
                            expect=0 ;;
                    esac
                fi ;;
        esac
        (( i++ ))
    done
    print -rl -- ${(u)out}
}

# Docs for one command: tldr cheatsheet + man SYNOPSIS/options, fallback --help.
_nl_doc() {
    local spec="$1" c=${1%% *} sub=${1#* } doc=""
    [[ $sub == $spec ]] && sub=""

    if ! whence -- "$c" >/dev/null 2>&1; then
        print -r -- "### $c: NOT INSTALLED on this machine. Do not use it."
        return
    fi
    local kind=$(whence -w -- "$c" 2>/dev/null)
    kind=${kind##*: }
    if [[ $kind == alias || $kind == function ]]; then
        doc+="($c is a user $kind: $(whence -- "$c" | head -c 300))"$'\n'
    fi

    # tldr cheatsheet (examples). Only keep real pages, not tealdeer notices.
    if (( $+commands[tldr] )); then
        local t
        t=$(tldr --raw -- ${sub:+$c-$sub} 2>/dev/null)
        [[ $t == *$'\n- '* ]] || t=$(tldr --raw -- "$c" 2>/dev/null)
        if [[ $t == *$'\n- '* ]]; then
            t="- ${t#*$'\n- '}"
            t=$(print -r -- "$t" | sed '/^$/d')
            doc+="Examples (tldr; may show GNU long flags, the Manual wins):"$'\n'"${t[1,900]}"$'\n'
        fi
    fi

    # man page: SYNOPSIS + DESCRIPTION/OPTIONS, formatting stripped.
    local page=${sub:+$c-$sub}; page=${page:-$c}
    local m
    m=$(MANWIDTH=100 GROFF_NO_SGR=1 man -P cat -- "$page" 2>/dev/null |
        sed $'s/\e\\[[0-9;]*m//g' | col -bx |
        awk '/^(SYNOPSIS|OPTIONS|DESCRIPTION)/{p=1} /^(EXAMPLES|SEE ALSO|ENVIRONMENT|EXIT STATUS|FILES|HISTORY|STANDARDS|BUGS|COMPATIBILITY|LEGACY)/{p=0} p' |
        tr -s ' ' | sed '/^ *$/d')
    if [[ -z $m && $kind == (command|file) ]]; then
        # No man page: try --help, then -h (3s timeout, no stdin).
        m=$(perl -e 'alarm 3; exec @ARGV' "$c" ${sub:+$sub} --help </dev/null 2>&1 | head -80)
        [[ $m == *(unrecognized|illegal|invalid|unknown)*option* || -z $m ]] &&
            m=$(perl -e 'alarm 3; exec @ARGV' "$c" ${sub:+$sub} -h </dev/null 2>&1 | head -80)
    fi
    [[ -n $m ]] && doc+="Manual:"$'\n'"$m"
    doc+=$m
    print -r -- "### ${spec}"$'\n'"${doc[1,$NL_DOC_CHARS]}"
}

# Full plain-text manual (or --help) for a command spec like "ls" or "git log". Cached per session.
typeset -gA _NL_MAN_CACHE
_nl_mantext() {
    local spec=$1 c=${1%% *} sub=${1#* }
    [[ $sub == $spec ]] && sub=""
    if [[ -z ${_NL_MAN_CACHE[$spec]+x} ]]; then
        local page=${sub:+$c-$sub} m; page=${page:-$c}
        m=$(MANWIDTH=200 GROFF_NO_SGR=1 man -P cat -- "$page" 2>/dev/null | sed $'s/\e\\[[0-9;]*m//g' | col -bx)
        if [[ -z $m ]] && (( $+commands[$c] )); then
            m=$(perl -e 'alarm 3; exec @ARGV' "$c" ${sub:+$sub} --help </dev/null 2>&1)
        fi
        _NL_MAN_CACHE[$spec]=$m
    fi
    print -r -- "${_NL_MAN_CACHE[$spec]}"
}

# Deterministic check: missing commands and flags not in this machine's manual.
# Prints one error per line; prints nothing if the command looks valid.
_nl_lint() {
    setopt localoptions extendedglob
    local -a w; w=(${(z)1})
    local i=1 n=${#w} tok spec="" man="" letters="" positional=0 flag k bad syn piped=0
    while (( i <= n )); do
        tok=${w[i]}
        case $tok in
            '|'|'|&') spec=""; piped=1; (( i++ )); continue ;;
            '||'|'&&'|';'|'&'|'('|')'|'{'|'}') spec=""; piped=0; (( i++ )); continue ;;
            *'>'*|'<'|'<<'|'<<<') (( i += 2 )); continue ;;
        esac
        if [[ -z $spec ]]; then
            if (( piped )) && [[ ${tok#\\} == (ls|eza|find|fd|du|df|echo|cd|mkdir|rm|trash|cp|mv|touch|open|date|pwd|stat|file) ]]; then
                print -r -- "- '${tok#\\}' does not read input from a pipe. Pass files as arguments (e.g. with xargs or find -exec) instead."
            fi
            piped=0
            if [[ $tok == [A-Za-z_][A-Za-z0-9_]#=* || $tok == (sudo|time|nohup|command|builtin|env) ]]; then
                (( i++ )); continue
            fi
            if [[ $tok == xargs ]]; then
                (( i++ ))
                while (( i <= n )) && [[ ${w[i]} == -* ]]; do
                    [[ ${w[i]} == -[IJLnPsE] ]] && (( i++ )); (( i++ ))
                done
                continue
            fi
            tok=${tok#\\}
            if ! whence -- "$tok" >/dev/null 2>&1; then
                print -r -- "- '$tok' is not installed on this machine. Use a different command."
                spec='?'; man=""; (( i++ )); continue
            fi
            spec=$tok
            if [[ $tok == (git|brew|docker|kubectl|npm) && -n ${w[i+1]} && ${w[i+1]} != -* ]]; then
                spec="$tok ${w[i+1]}"; (( i++ ))
            fi
            man=$(_nl_mantext "$spec"); positional=0; letters=""
            # BSD-style SYNOPSIS clusters like [-ABCFGHL] -> allowed short letters
            if [[ $man == *SYNOPSIS* ]]; then
                syn=${${man#*SYNOPSIS}%%DESCRIPTION*}
                letters=$(print -r -- "$syn" | grep -oE '(^|[[ |])-[A-Za-z0-9@%]+' | tr -d ' [|-' | tr -d '\n')
                # plus options documented in the body ("     -r      Same as -R")
                letters+=$(print -r -- "$man" | grep -E '^ +-' | grep -oE '(^|[ ,])-[A-Za-z0-9@%]([ ,]|$)' | tr -d ' ,-' | tr -d '\n')
                [[ $spec == cp ]] && letters+=r   # undocumented but supported
                (( ${#letters} < 3 )) && letters=""
            fi
            (( i++ )); continue
        fi
        if [[ -n $man ]]; then
            if [[ $tok == --[A-Za-z]* ]]; then
                flag=${tok%%=*}
                [[ $man == *"$flag"* ]] || print -r -- "- '$spec' on macOS has no option '$flag'."
            elif [[ -n $letters && $positional == 0 && $tok == -[A-Za-z]## ]]; then
                bad=""
                for k in ${(s::)${tok#-}}; do [[ $letters == *"$k"* ]] || bad+=$k; done
                [[ -n $bad ]] && print -r -- "- '$spec' on macOS has no option(s): -${(j: -:)${(s::)bad}}."
            elif [[ $tok != -* ]]; then
                positional=1
            fi
        fi
        (( i++ ))
    done
}

# Installed tools worth knowing about (cheap check, no PATH dump).
_nl_tools_context() {
    local -a have
    local t
    # Only drop-in alternatives, shown with what they replace. Listing every tool
    # (git, docker, ...) makes small models use them for unrelated requests.
    local -A alt=(rg grep fd find bat cat dust du duf df sd sed)
    for t in ${(k)alt}; do
        (( $+commands[$t] )) && have+="$t (instead of ${alt[$t]})"
    done
    (( ${#have} )) && print -r -- "Optional installed alternatives: ${(j:, :)have}. Standard BSD tools are always fine."
}

# In pipes/chains, aliases like ls -> eza (icons, different flags) break things, so prefix
# such words with "\" to run the real command. rm -> trash is kept on purpose.
_nl_unalias() {
    setopt localoptions extendedglob
    local cmd=$1 a first
    # Simple single command (e.g. "ls -a"): keep your alias (eza with icons).
    # Only bypass aliases when output is piped/chained/captured, where icons and eza flags break things.
    local -a w; w=(${(z)cmd})
    local t complex=0
    [[ $cmd == *'$('* ]] && complex=1
    for t in $w; do
        case $t in '|'|'|&'|'&&'|'||'|';'|*'>'*) complex=1; break ;; esac
    done
    if (( ! complex )); then
        # Simple command: keep the alias, unless it is ls->eza with a flag whose meaning
        # differs between BSD ls and eza (e.g. -t, -h, -S, -c, -u, --anything).
        local c0=${w[1]} f bad=0
        if [[ -n ${aliases[$c0]} && ${${(z)aliases[$c0]}[1]} == eza ]] && (( $+commands[$c0] )); then
            for f in ${w[2,-1]}; do
                [[ $f == --* ]] && { bad=1; break }
                [[ $f == -* && ${f#-} != [lAa1RrdF]## ]] && { bad=1; break }
            done
            (( bad )) && cmd="\\$cmd"
        fi
        print -r -- "$cmd"; return
    fi
    for a in ${(k)aliases}; do
        [[ $a == rm || $a != [A-Za-z0-9_-]## ]] && continue
        first=${${(z)aliases[$a]}[1]}
        [[ $first == $a ]] && continue          # e.g. grep='grep --color' is harmless
        (( $+commands[$a] )) || continue        # alias-only names (la, l) are fine as is
        cmd=$(print -r -- "$cmd" | sed -E "s/(^|[|;&(][[:space:]]*)$a([[:space:])]|\$)/\\1\\\\$a\\2/g")
    done
    print -r -- "$cmd"
}

_nl_call() {   # $1 = messages json ; prints content
    local payload response
    payload=$(jq -n \
        --arg model "$NL_MODEL" \
        --arg system "$2" \
        --argjson messages "$1" \
        '{model:$model, stream:false, think:false,
          messages: ([{role:"system", content:$system}] + $messages),
          options:{temperature:0, num_predict:256, num_ctx:8192}}') || return 1
    response=$(curl -sS --fail "$NL_API" -H "Content-Type: application/json" -d "$payload") || return 1
    printf '%s' "$response" | jq -r '.message.content // empty' |
        sed -E '/^```/d; s/^[[:space:]]*\$ //; s/^[[:space:]]+//; s/[[:space:]]+$//' |
        sed '/^$/d'
}

nl() {
    local continue_mode=false
    if [[ "$1" == "-c" || "$1" == "--continue" ]]; then
        continue_mode=true
        shift
    fi
    if [[ $# -eq 0 ]]; then
        echo 'Usage: nl [-c|--continue] <instruction>'
        return 1
    fi

    local request="$*"
    local history="$NL_HISTORY"
    local messages command draft docs
    [[ "$continue_mode" == false ]] && history='[]'

    local system_prompt
    system_prompt=$(cat <<EOF
You translate natural language into ONE macOS zsh command.
Output ONLY the command. No reasoning, markdown, or explanation.

Environment:
- macOS with zsh. Current directory: $PWD
- Today is $(date '+%A %Y-%m-%d %H:%M').
- Use macOS BSD utilities, NOT GNU/Linux utilities.
- Never use GNU-specific flags such as ls --time-style.
- $(_nl_tools_context)
- Prefer these installed tools when they fit better; never use a tool not installed.

Behavior:
- Use conversation history to resolve references such as "those" or "it".
- Preserve file types, paths, and other constraints from conversation history.
- In continuation mode, retain previous constraints unless explicitly changed.
- Interpret "today" as the current calendar day, not the last 24 hours.
- Avoid destructive commands and sudo.
- If the user pastes an error message, find its cause and output a DIFFERENT command that avoids it. Never just add '|| echo'.
- ls/eza do not read filenames from a pipe: use 'ls *.py', not 'ls | something-ls'.
- Only use tools the request needs. Do NOT use git unless the user mentions git, commits, branches or a repo.
- Do NOT use docker, brew, npm, etc. unless the user asks about them.

Examples:
User: list all python files
ls *.py
User: list python files recursively
find . -type f -name "*.py"
User: list files modified today
find . -maxdepth 1 -type f -newermt "$(date +%Y-%m-%d)"
User: count lines in all markdown files
find . -type f -name "*.md" -exec wc -l {} +
User: show the 10 largest files in Downloads
find ~/Downloads -type f -exec du -h {} + | sort -rh | head -n 10
User: what is using port 3000
lsof -nP -iTCP:3000 -sTCP:LISTEN
User: show last 5 git commits
git log --oneline -5
EOF
)

    messages=$(jq -n --argjson h "$history" --arg r "$request" \
        '$h + [{"role":"user","content":$r}]') || return 1

    print -n -- $'\e[2m… thinking\e[0m'
    draft=$(_nl_call "$messages" "$system_prompt") || { print; return 1; }
    command=$draft

    # Verify: lint flags against this machine's manuals; on errors, feed docs + errors back.
    if [[ $NL_VERIFY != 0 && -n $command ]]; then
        local round=0 lint spec fixed vmsgs prev
        while (( round < NL_MAX_FIX )); do
            print -n -- $'\r\e[2m… checking flags\e[0m\e[K'
            lint=$(_nl_lint "$command")
            [[ -z $lint && ( $NL_VERIFY != 2 || $round -gt 0 ) ]] && break
            (( round++ ))
            print -n -- $'\r\e[2m… fixing ('$round')\e[0m\e[K'
            docs=""
            for spec in ${(f)"$(_nl_commands_in "$command" | head -4)"}; do
                docs+="$(_nl_doc "$spec")"$'\n\n'
            done
            # Fresh single-turn prompt: small models anchor less on their own previous answer.
            vmsgs=$(jq -n --argjson h "$history" --arg req "$request" --arg d "$command" --arg docs "$docs" --arg lint "$lint" \
                '$h + [{"role":"user","content":(
                   "Task: " + $req + "\n\nCandidate command:\n" + $d + "\n\n" +
                   (if $lint != "" then "This command FAILS on macOS:\n" + $lint +
                      "\nDo NOT use those options again. GNU long options like --sort, --time-style, --human-readable do not exist on macOS ls/date/stat/etc. Use the single-letter BSD options from the manual below.\n\n"
                    else "" end) +
                   "Manual pages from THIS Mac:\n\n" + $docs +
                   "\nWrite a corrected command that does the task, using only options shown in these manuals. Output ONLY the command.")}]')
            fixed=$(_nl_call "$vmsgs" "$system_prompt") || break
            [[ -z $fixed || $fixed == $command ]] && break
            command=$fixed
        done
        lint=$(_nl_lint "$command")
        [[ -n $lint ]] && print -r -- $'\r\e[K\e[33m⚠ may not work on macOS:\e[0m'$'\n'"$lint"
    fi
    print -n -- $'\r\e[K'
    [[ -n $NL_DEBUG ]] && print -r -- "[draft] $draft"$'\n'"[final] $command"

    if [[ -z "$command" ]]; then
        echo "No command generated."
        return 1
    fi
    command=$(_nl_unalias "$command")

    NL_HISTORY=$(jq -c --arg r "$request" --arg c "$command" \
        '. + [{"role":"user","content":$r},{"role":"assistant","content":$c}]' <<< "$history") || return 1

    if _nl_is_readonly "$command"; then
        # Read-only: drop into the edit buffer, press Enter to run.
        print -rz -- "$command"
        return
    fi

    # Possibly writes something: show and confirm.
    print -r -- $'\e[1;33m⚠  modifies something:\e[0m'
    print -r -- "   $command"
    local ans
    read -k 1 "ans?Run it? [y/N/e=edit] "
    print
    case $ans in
        [yY])
            print -rs -- "$command"     # add to shell history
            eval "$command" ;;
        [eE])
            print -rz -- "$command" ;;
        *)
            print 'Cancelled.' ;;
    esac
}
