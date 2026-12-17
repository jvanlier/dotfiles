#!/bin/bash
set -eu

# shellcheck source=bootstrap-common.sh
source bootstrap-common.sh

# Homebrew
HOMEBREW_INSTALL_COMMIT="6096e4c85b4908be92dafd6e9a49633622a0003e"
HOMEBREW_INSTALL_SHA256="1a3e980f037257256f665a6dd3a67091d6f760e62459ea73c1bbd2e454c6530b"

echo "Checking for Homebrew..."
if ! command -v brew > /dev/null ; then
    echo "Looks like homebrew is not installed, proceeding with install."
    BREW_TMP="$(mktemp -d)"
    curl -fsSL "https://raw.githubusercontent.com/Homebrew/install/${HOMEBREW_INSTALL_COMMIT}/install.sh" -o "${BREW_TMP}/install.sh"
    verify_sha256 "${BREW_TMP}/install.sh" "${HOMEBREW_INSTALL_SHA256}"
    /bin/bash "${BREW_TMP}/install.sh"
    rm -rf "${BREW_TMP}"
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
pip install --upgrade "pip==${PIP_VERSION}"
pip install --upgrade "pipx==${PIPX_VERSION}"
pipx install "prek==${PREK_VERSION}"             # faster drop-in replacement for pre-commit
pipx install "pre-commit==${PRE_COMMIT_VERSION}"  # keep pre-commit available for backwards compatibility


# Zsh
echo -e "\nChecking for oh my zsh..."

if [ ! -d "${HOME}/.oh-my-zsh" ]; then
    echo "Could not find oh-my-zsh dir. Installing..."
    git_clone_pinned "https://github.com/ohmyzsh/ohmyzsh.git" "${OMZ_COMMIT}" "${HOME}/.oh-my-zsh"
    echo "Installing oh-my-zsh plugins..."
    git_clone_pinned "https://github.com/zsh-users/zsh-autosuggestions.git" "${ZSH_AUTOSUGGESTIONS_COMMIT}" "${HOME}/.oh-my-zsh/custom/plugins/zsh-autosuggestions"
    git_clone_pinned "https://github.com/peterhurford/git-it-on.zsh.git" "${GIT_IT_ON_COMMIT}" "${HOME}/.oh-my-zsh/custom/plugins/git-it-on"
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

install_tmux_config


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
# Uses `restore` (not `sync`) to install the exact commits pinned in lazy-lock.json.
echo "Pre-syncing neovim plugins (best-effort)..."
if command -v timeout > /dev/null; then
    timeout 120 nvim --headless "+Lazy! restore" +qa 2>/dev/null || true
else
    nvim --headless "+Lazy! restore" +qa 2>/dev/null || true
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
HERDR_CORE_VERSION="0.1.23"

install_herdr_core() {
    case "$(uname -m)" in
        arm64|aarch64)
            HC_ARCH="aarch64"
            HC_SHA256="42627cb9328d181b80aaa82f64e4f404fd7df12f9f8c723269d7208d5ea76d09"
            ;;
        x86_64)
            HC_ARCH="x86_64"
            HC_SHA256="e0fb56a1ed6209bfff082ad78344e2b5847fbe3122db55df355d5bbb4c2a8e33"
            ;;
        *)
            echo "Unsupported architecture for herdr-core: $(uname -m)" >&2
            return 1
            ;;
    esac
    HC_URL="https://releases.herdr.dev/core/${HERDR_CORE_VERSION}/herdr-core-macos-${HC_ARCH}.tar.gz"
    HC_TMP="$(mktemp -d)"
    echo "Downloading herdr-core ${HERDR_CORE_VERSION} for ${HC_ARCH}..."
    curl -fsSL "${HC_URL}" -o "${HC_TMP}/herdr-core.tar.gz"
    verify_sha256 "${HC_TMP}/herdr-core.tar.gz" "${HC_SHA256}"
    tar -xzf "${HC_TMP}/herdr-core.tar.gz" -C "${HC_TMP}"
    /usr/bin/codesign --verify --strict \
        -R '=identifier "dev.herdr.core" and anchor apple generic and certificate leaf[subject.OU] = "2W9652Q7QR"' \
        "${HC_TMP}/Herdr Core.app"
    mkdir -p "${HOME}/.local/bin"
    "${HC_TMP}/Herdr Core.app/Contents/MacOS/herdr-core" --hc-install-bundle \
        "${HC_TMP}/Herdr Core.app/Contents/MacOS/herdr-core" \
        "${HOME}/.local/bin/herdr-core"
    if ! command -v hc > /dev/null 2>&1 && [ ! -e "${HOME}/.local/bin/hc" ]; then
        ln -s herdr-core "${HOME}/.local/bin/hc"
    fi
    rm -rf "${HC_TMP}"
}

echo -e "\nConfiguring Herdr..."
if [ ! -e "${HOME}/.local/bin/herdr-core" ] && ! command -v herdr-core > /dev/null; then
    install_herdr_core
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
