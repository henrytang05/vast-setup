export FUNCNEST=100000
export EDITOR=nvim
export VISUAL=nvim
export STARSHIP_CONFIG=~/.config/starship.toml

export PATH="/opt/homebrew/bin:$PATH"
export PATH="/opt/homebrew/opt/trash-cli/bin:$PATH"
export PATH="$HOME/.cargo/bin:$PATH"

export GIT_CONFIG_GLOBAL=~/.config/git/.gitconfig

export ZDOTDIR="$HOME/.config/zsh"
export ZHIDDEN="$HOME/.config/.zsh_env"

export HISTFILE="$ZHIDDEN/.zsh_history"

# macOS only: on the box it would steer uv away from the CARLA Python 3.10 venv.
if [[ "$OSTYPE" == darwin* ]]; then export UV_PYTHON=3.12; fi
# export TERM=screen-256color
# export ZSH_TMUX_AUTOSTART=true
# export TERM=xterm-256color
# export PATH="$PATH:/opt/nvim-linux64/bin" # nvim

#
# export VI_MODE_SET_CURSOR=true
# export ZOXIDE_CMD_OVERRIDE="cd"
# export VI_MODE_RESET_PROMPT_ON_MODE_CHANGE=true
#
# export VI_MODE_CURSOR_NORMAL=2
# export VI_MODE_CURSOR_VISUAL=6
# export VI_MODE_CURSOR_INSERT=6
# export VI_MODE_CURSOR_OPPEND=4


# Android SDK
# export PATH=$PATH:~/Library/Android/sdk/platform-tools
export ANDROID_HOME=$HOME/Library/Android/sdk
export PATH=$PATH:$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator

HISTSIZE=10000000
SAVEHIST=10000000

setopt SHARE_HISTORY             # Share history between all sessions.
setopt HIST_EXPIRE_DUPS_FIRST    # Expire duplicate entries first when trimming history.
setopt HIST_IGNORE_DUPS          # Don't record an entry that was just recorded again.
setopt HIST_IGNORE_ALL_DUPS      # Delete old recorded entry if new entry is a duplicate.
setopt HIST_FIND_NO_DUPS         # Do not display a line previously found.
setopt HIST_SAVE_NO_DUPS         # Don't write duplicate entries in the history file.
setopt HIST_REDUCE_BLANKS        # Remove superfluous blanks before recording entry.
setopt HIST_IGNORE_SPACE

# Course user: the Coursera CARLA client needs Python 3.6 (setup-course.sh puts it here).
if [[ -x ~/opt/py36/bin/python ]]; then path=(~/opt/py36/bin $path); fi
