#!/bin/bash
set -eu

# shellcheck source=bootstrap-common.sh
source bootstrap-common.sh

# Homebrew
echo "Checking for Homebrew..."
if ! command -v brew > /dev/null ; then
    echo "Looks like homebrew is not installed, proceeding with install."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
else
    echo "Homebrew seems to be installed, trying to update.."
    brew update
fi


# Various Homebrew-installable tools.
brew install \
        neovim `# replaces vim` \
        fzf `# fuzzy search` \
	jq `# json processor` \
	gnu-sed `# default sed differs from Linux equivalent` \
	htop \
	rectangle `# replacement for ShiftIt` \
	postgresql `# requirement for pip install psycopg2-binary` \
	libjpeg `# requirement for pip install pillow` \
	hadolint `# linter for Dockerfiles` \
	dive `# useful tool to inspect docker images` \
	ncdu `# ncurses du (find big files/dirs fast)` \
    kubectx `# kubectx and kubens, simplify k8s access` \
    k9s `# simplify k8s access even more` \
    ripgrep `# nvim: required by telescope live_grep` \
    fd `# nvim: required by telescope find_files` \
    node `# nvim: required by Mason for basedpyright/jsonls/yamlls LSP servers` \
    tree-sitter-cli `# nvim: required by nvim-treesitter (main branch) to build parsers` \
    coreutils `# nvim: provides timeout, used during plugin presync` \
    bat `# cat with syntax highlighting and git integration` \
    git-delta `# pretty git diffs` \
    shellcheck `# shell script linter` \
    starship `# cross-shell prompt (replaces powerlevel10k)` \
    shellcheck `# shell script linter` \
    tmux `# terminal multiplexer` \
    worktrunk `# git worktree management`
brew install --cask \
    font-jetbrains-mono-nerd-font `# full Nerd Font glyph range for nvim-web-devicons and the starship prompt` \
    herdr-app `# Herdr: desktop app for terminals and coding agents (self-updating)`

# Pyenv
echo "Checking for pyenv..."
if ! command -v pyenv > /dev/null ; then
    echo "Looks like pyenv is not installed, proceeding with install through brew."
    brew install pyenv
else
    echo "pyenv seems to be installed"
fi

pyenv install -s "${PY3_VERSION}"
pyenv global "${PY3_VERSION}"
pip install --upgrade pip
pip install --upgrade pipx
pipx install prek       # faster drop-in replacement for pre-commit
pipx install pre-commit  # keep pre-commit available for backwards compatibility


# Zsh
echo -e "\nChecking for oh my zsh..."

if [ ! -d "${HOME}/.oh-my-zsh" ]; then
    echo "Could not find oh-my-zsh dir. Installing..."
    export CHSH=no  # chsh is no longer needed since MacOS Catalina
    export RUNZSH=no  # by default, it runs zsh directly and this script does not continue
    sh -c "$(curl -fsSL https://raw.github.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
    echo "Installing oh-my-zsh plugins..."
    git clone --depth=1 https://github.com/zsh-users/zsh-autosuggestions "${HOME}/.oh-my-zsh/custom/plugins/zsh-autosuggestions"
    git clone --depth=1 https://github.com/peterhurford/git-it-on.zsh "${HOME}/.oh-my-zsh/custom/plugins/git-it-on"
else
    echo "oh my zsh already installed, skipping"
fi

if [ -f ~/.zshrc ]; then
    ZSHRC_BAK="${HOME}/.zshrc.bak.${TS}"
    echo "Copying old ~/.zshrc to ${ZSHRC_BAK}"
    cp ~/.zshrc "${ZSHRC_BAK}"
fi
cp dotfiles/.zshrc ~/.zshrc

# Starship prompt config:
mkdir -p "${HOME}/.config"
cp dotfiles/config/starship.toml ~/.config/starship.toml


# Neovim
echo -e "\nConfiguring neovim..."

cp dotfiles/.ideavimrc ~/.ideavimrc

NVIM_CONFIG_DIR="${HOME}/.config/nvim"
if [ -d "${NVIM_CONFIG_DIR}" ]; then
    echo "Backing up existing nvim config to ${NVIM_CONFIG_DIR}.bak.${TS}"
    cp -r "${NVIM_CONFIG_DIR}" "${NVIM_CONFIG_DIR}.bak.${TS}"
    rm -rf "${NVIM_CONFIG_DIR}"
fi
mkdir -p "${HOME}/.config"
cp -r dotfiles/config/nvim "${NVIM_CONFIG_DIR}"

# Best-effort headless plugin presync; Mason LSP installs are skipped when headless.
echo "Pre-syncing neovim plugins (best-effort)..."
if command -v timeout > /dev/null; then
    timeout 120 nvim --headless "+Lazy! sync" +qa 2>/dev/null || true
else
    nvim --headless "+Lazy! sync" +qa 2>/dev/null || true
fi

# Enable repeating keys (disable the popup to select diacritics etc):
defaults write -g ApplePressAndHoldEnabled -bool false

# Speed up key repeat and shorten the initial delay before repeat starts:
defaults write -g KeyRepeat -int 2
defaults write -g InitialKeyRepeat -int 20

# Deploy global Git attributes and ignore rules.
mkdir -p "${HOME}/.config/git"
cp dotfiles/config/git/attributes "${HOME}/.config/git/attributes"
git config --global core.attributesFile "${HOME}/.config/git/attributes"
cp dotfiles/config/git/ignore "${HOME}/.config/git/ignore"
git config --global core.excludesFile "${HOME}/.config/git/ignore"

# Deploy Worktrunk base config (loaded via WORKTRUNK_SYSTEM_CONFIG_PATH in .zshrc,
# leaving ~/.config/worktrunk/config.toml untouched for machine-local overrides).
mkdir -p "${HOME}/.config/worktrunk"
cp dotfiles/config/worktrunk/config.base.toml "${HOME}/.config/worktrunk/config.base.toml"

# Bat & Delta custom Iceberg syntax theme (delta reads bat's theme cache):
BAT_THEMES_DIR="$(bat --config-dir)/themes"
mkdir -p "${BAT_THEMES_DIR}"
cp dotfiles/config/bat/themes/iceberg.tmTheme "${BAT_THEMES_DIR}/iceberg.tmTheme"
bat cache --build

# Configure delta as default git pager
git config --global core.pager delta
git config --global interactive.diffFilter "delta --color-only"
git config --global delta.navigate true
git config --global delta.dark true
git config --global delta.syntax-theme iceberg
git config --global delta.file-style '#89b8c2'
git config --global delta.file-decoration-style '#89b8c2 ul'
git config --global delta.hunk-header-decoration-style '#89b8c2 box'
git config --global delta.hunk-header-file-style '#89b8c2'
git config --global delta.hunk-header-line-number-style '#89b8c2'
git config --global merge.conflictStyle zdiff3

# Rectangle: deploy custom window-snapping shortcuts (tuned for Kinesis Advantage 2 layout).
# Quit first (Rectangle rewrites its prefs on exit), wipe the domain so ONLY these
# shortcuts are bound (no stock defaults linger), write our set, then relaunch.
echo -e "\nConfiguring Rectangle shortcuts..."
osascript -e 'quit app "Rectangle"' 2>/dev/null || true
defaults delete com.knollsoft.Rectangle 2>/dev/null || true

defaults write com.knollsoft.Rectangle leftHalf        '{ keyCode = 123; modifierFlags = 1310720; }'
defaults write com.knollsoft.Rectangle rightHalf       '{ keyCode = 124; modifierFlags = 1310720; }'
defaults write com.knollsoft.Rectangle topHalf         '{ keyCode = 126; modifierFlags = 1572864; }'
defaults write com.knollsoft.Rectangle bottomHalf      '{ keyCode = 125; modifierFlags = 1572864; }'
defaults write com.knollsoft.Rectangle topLeft         '{ keyCode = 18;  modifierFlags = 1310720; }'
defaults write com.knollsoft.Rectangle topRight        '{ keyCode = 19;  modifierFlags = 1310720; }'
defaults write com.knollsoft.Rectangle bottomLeft      '{ keyCode = 20;  modifierFlags = 1310720; }'
defaults write com.knollsoft.Rectangle bottomRight     '{ keyCode = 21;  modifierFlags = 1310720; }'
defaults write com.knollsoft.Rectangle maximize        '{ keyCode = 42;  modifierFlags = 1572864; }'
defaults write com.knollsoft.Rectangle nextDisplay     '{ keyCode = 45;  modifierFlags = 1572864; }'
defaults write com.knollsoft.Rectangle previousDisplay '{ keyCode = 35;  modifierFlags = 1572864; }'

# Mark config as established so Rectangle does not re-add its built-in default shortcuts.
defaults write com.knollsoft.Rectangle alternateDefaultShortcuts -int 1
defaults write com.knollsoft.Rectangle subsequentExecutionMode  -int 1

open -a Rectangle

# Herdr: the app needs herdr-core (`hc`), which runs the terminals. Install it once;
# after that the app keeps it current.
echo -e "\nConfiguring Herdr..."
if [ ! -e "${HOME}/.local/bin/herdr-core" ] && ! command -v herdr-core > /dev/null; then
    curl -fsSL https://releases.herdr.dev/core/install.sh | sh
fi

mkdir -p "${HOME}/.config/herdr-app/layouts"
cp dotfiles/config/herdr-app/keys.json "${HOME}/.config/herdr-app/keys.json"
# my-main: the standard layout without fading unfocused panes (veil 0).
cp dotfiles/config/herdr-app/layouts/my-main.json "${HOME}/.config/herdr-app/layouts/my-main.json"
herdr-app "do" layout.switch '{"name":"my-main"}' > /dev/null 2>&1 \
    || echo "Open Herdr and switch to the my-main layout (Ctrl+Shift+L)."

echo -e "\nAll done!"
echo "The prompt is now Starship (config: ~/.config/starship.toml). Requires a Nerd Font."
echo "If this is the first time setting up iTerm2, set the font to 'JetBrainsMono Nerd Font' in iTerm2 → Settings → Profiles → Text → Font."
echo "To remap Caps Lock to Escape: System Settings → Keyboard → Keyboard Shortcuts → Modifier Keys → set Caps Lock key to Escape."
echo -e "You will also have to reboot to enable repeating keys.\n\nRunning zsh now..."

zsh
