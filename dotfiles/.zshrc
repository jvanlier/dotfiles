export ZSH="${HOME}/.oh-my-zsh"

# Prompt is Starship (initialized near the bottom); let oh-my-zsh handle plugins only.
ZSH_THEME=""

# Disable auto-setting terminal title:
DISABLE_AUTO_TITLE="true"

# Display red dots whilst waiting for completion:
COMPLETION_WAITING_DOTS="true"

plugins=(
  git
  zsh-autosuggestions
  vi-mode
  git-it-on
  fzf
)

# Use GNU ls when available on macOS so broken symlinks can be colored.
zstyle ':omz:lib:theme-and-appearance' gnu-ls yes

# Extra completion dirs, picked up by oh-my-zsh's compinit ((N) skips missing ones):
fpath=( ~/.zfunc(N) /opt/homebrew/share/zsh/site-functions(N) $fpath )

source $ZSH/oh-my-zsh.sh

# Highlight broken symlinks and their missing targets in red.
export LS_COLORS="${LS_COLORS:+${LS_COLORS}:}or=01;31:mi=01;31"

# User configuration
#
# Set personal aliases, overriding those provided by oh-my-zsh libs,
# plugins, and themes. Aliases can be placed here, though oh-my-zsh
# users are encouraged to define aliases within the ZSH_CUSTOM folder.
# For a full list of active aliases, run `alias`.
alias icloud="${HOME}/Library/Mobile\ Documents/com~apple~CloudDocs"
alias up="cd .."
alias cd..="cd .."

# For vi-mode, switch to block in command mode. And vertical bar for insert
# mode. Sources:
# https://emily.st/2013/05/03/zsh-vi-cursor/
# https://github.com/neovim/neovim/issues/2583
function zle-line-init
{
    echo -ne '\e[6 q'  # line cursor on new prompt
}

function zle-keymap-select
{
    # change cursor shape in iTerm2
    case $KEYMAP in
        vicmd)       echo -ne '\e[1 q';; # block cursor
        viins|main)  echo -ne '\e[6 q';; # line cursor
    esac

    zle reset-prompt
    zle -R
}

function zle-line-finish
{
    echo -ne '\e[1 q';  # block cursor
}

zle -N zle-line-init
zle -N zle-line-finish
zle -N zle-keymap-select

# Locale (was needed on MacOS at one point, doesn't seem to hurt elsewhere):
export LC_ALL=en_US.UTF-8
export LANG=en_US.UTF-8

# Needed for 256-color terminal support on Linux:
export TERM='xterm-256color'

# Pyenv:
PYENV_ROOT="${HOME}/.pyenv"
if [ -d "${PYENV_ROOT}" ] ; then
    export PYENV_ROOT
    export PATH="$PYENV_ROOT/bin:${PATH}"
    eval "$(pyenv init --path)"
fi

# Pipx:
export PATH="$HOME/.local/bin:$PATH"

# Poetry:
export PATH="$HOME/.poetry/bin:$PATH"
alias pr="poetry run"
alias pycheck="poetry run black . && poetry run isort . && poetry run flake8 && poetry run pytest"

# Neovim:
export EDITOR=nvim
alias vim=nvim
alias vi=nvim

# Bat:
export BAT_THEME=iceberg

# Make Docker builds readable on dark background (default is dark blue):
export BUILDKIT_COLORS='run=137,184,194:cancel=137,184,194'

# Kube:
alias k=kubectl
# List nodes with instance type, sorted by time:
alias kgn="\
  kubectl get nodes \
  --label-columns node.kubernetes.io/role,kubernetes.io/arch,node.kubernetes.io/instance-type \
  --sort-by=\".status.conditions[?(@.reason == 'KubeletReady' )].lastTransitionTime\""

# Worktrunk base config + shell integration (directory switching & completions).
# Base config lives in config.base.toml so ~/.config/worktrunk/config.toml stays
# untouched for machine-local overrides and [projects.*] entries.
export WORKTRUNK_SYSTEM_CONFIG_PATH="${HOME}/.config/worktrunk/config.base.toml"
if command -v wt >/dev/null 2>&1; then eval "$(command wt config shell init zsh)"; fi

# Starship prompt (renders only on Enter; no SIGWINCH redraw on window resize).
# To customize, edit ~/.config/starship.toml.
eval "$(starship init zsh)"

# Machine/work-specific config (not in repo):
[[ ! -f ~/.zshrc_local ]] || source ~/.zshrc_local
