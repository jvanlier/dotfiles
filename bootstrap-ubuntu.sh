#!/bin/bash
set -eu

# shellcheck source=bootstrap-common.sh
source ./bootstrap-common.sh

sudo apt update
sudo apt install --yes \
    git curl `# basic tools` \
    zsh \
    fzf `# fuzzy search` \
    jq `# json processor` \
    htop \
    make `# nvim: needed by telescope-fzf-native build step` \
    build-essential `# nvim: C compiler needed by nvim-treesitter to build parsers` \
    xz-utils `# nvim: needed to extract neovim tarball` \
    ripgrep `# nvim: required by telescope live_grep` \
    fd-find `# nvim: required by telescope find_files (binary name: fdfind)` \
    ncdu `# ncurses du (find big files/dirs fast)` \
    bat `# cat with syntax highlighting (binary name: batcat on Debian/Ubuntu)` \
    shellcheck `# shell script linter` \
    tmux `# terminal multiplexer`

# Neovim: apt version is too old on Ubuntu 24.04 / Debian 12; install from GitHub release.
NVIM_VERSION="0.12.2"
NVIM_COMMIT="4b35336f6f850ce68a230716401cdaa21bdb6a25"  # v0.12.2

# Prebuilt path: fast, used everywhere with a normal 4KB memory page size
# (x86_64, most aarch64, CI runners, Docker builds).
install_neovim_prebuilt() {
    case "$(uname -m)" in
        x86_64)
            NVIM_TARBALL="nvim-linux-x86_64.tar.gz"
            NVIM_SHA256="31cf85945cb600d96cdf69f88bc68bec814acbff50863c5546adef3a1bcef260"
            ;;
        aarch64)
            NVIM_TARBALL="nvim-linux-arm64.tar.gz"
            NVIM_SHA256="f697d4e4582b6e4b5c3c26e76e06ce26efa08ba1768e03fd2733fcc422bb0490"
            ;;
        *)
            echo "Unsupported architecture: $(uname -m)" >&2
            return 1
            ;;
    esac
    NVIM_URL="https://github.com/neovim/neovim/releases/download/v${NVIM_VERSION}/${NVIM_TARBALL}"
    NVIM_TMP="$(mktemp -d)"
    echo "Downloading neovim ${NVIM_VERSION} for $(uname -m)..."
    curl -fsSL "${NVIM_URL}" -o "${NVIM_TMP}/${NVIM_TARBALL}"
    verify_sha256 "${NVIM_TMP}/${NVIM_TARBALL}" "${NVIM_SHA256}"
    sudo tar -C /usr/local --strip-components=1 -xzf "${NVIM_TMP}/${NVIM_TARBALL}"
    rm -rf "${NVIM_TMP}"
}

# Source path: the prebuilt release bundles a LuaJIT built for 4KB memory pages
# and segfaults on every invocation (incl. `nvim --version`) under a 16KB-page
# kernel, e.g. the Raspberry Pi 5 default arm64 kernel. Building from source
# picks up the system page size. Slow, only taken when 16KB pages are detected.
install_neovim_from_source() {
    echo "Building neovim ${NVIM_VERSION} from source (16KB memory pages detected)..."
    sudo apt install --yes ninja-build gettext cmake unzip
    NVIM_SRC="$(mktemp -d)"
    git_clone_pinned "https://github.com/neovim/neovim.git" "${NVIM_COMMIT}" "${NVIM_SRC}"
    make -C "${NVIM_SRC}" CMAKE_BUILD_TYPE=RelWithDebInfo
    sudo make -C "${NVIM_SRC}" install
    rm -rf "${NVIM_SRC}"
}

install_neovim() {
    if [ "$(getconf PAGESIZE)" = "16384" ]; then
        install_neovim_from_source
    else
        install_neovim_prebuilt
    fi
    echo "Neovim installed: $(nvim --version | head -1)"
}

if ! command -v nvim > /dev/null; then
    install_neovim
else
    echo "neovim already installed: $(nvim --version | head -1)"
fi

# tree-sitter CLI: required by nvim-treesitter (main branch) to build parsers.
# apt's version is too old; install the prebuilt binary from GitHub release.
#
# The prebuilt binaries are dynamically linked against glibc. From v0.25.0 they
# are built on a newer toolchain and require GLIBC_2.39, which Debian 12
# bookworm (glibc 2.36, e.g. Raspberry Pi OS) does not have:
#   tree-sitter: /lib/.../libc.so.6: version `GLIBC_2.39' not found
# v0.24.7 is the last release that links against an older glibc; it still runs
# on newer systems (glibc is backward compatible) and builds every parser we
# need. Pick it when the system glibc is too old for the latest CLI.
install_tree_sitter_cli() {
    local glibc arch
    glibc="$(getconf GNU_LIBC_VERSION 2>/dev/null | awk '{print $2}')"
    arch="$(uname -m)"
    if [ -n "${glibc}" ] && [ "$(printf '%s\n2.39\n' "${glibc}" | sort -V | head -n1)" != "2.39" ]; then
        TS_VERSION="0.24.7"  # glibc < 2.39
        case "${arch}" in
            x86_64)  TS_ASSET="tree-sitter-linux-x64.gz";   TS_SHA256="628fa0e1c4d78b5d4f7de64b6ab42fc050e3bee14cb92a076beb82d762d76d69" ;;
            aarch64) TS_ASSET="tree-sitter-linux-arm64.gz"; TS_SHA256="bad9cd53adcbd18df33084bb811b8cf7868fffd79437acfc83ac1025e7574c78" ;;
            *)
                echo "Unsupported architecture for tree-sitter CLI: ${arch}" >&2
                return 1
                ;;
        esac
    else
        TS_VERSION="0.26.9"  # glibc >= 2.39 (or undetectable)
        case "${arch}" in
            x86_64)  TS_ASSET="tree-sitter-linux-x64.gz";   TS_SHA256="9ce82137caa65864e7ca8b869fd391cef88c9bd2a01c4371b9c4dd26c2585efb" ;;
            aarch64) TS_ASSET="tree-sitter-linux-arm64.gz"; TS_SHA256="c8feeb32115958cb44442ca4d68f6d66cf7605dbd65681e62342181ebdd6db3b" ;;
            *)
                echo "Unsupported architecture for tree-sitter CLI: ${arch}" >&2
                return 1
                ;;
        esac
    fi
    TS_URL="https://github.com/tree-sitter/tree-sitter/releases/download/v${TS_VERSION}/${TS_ASSET}"
    TS_TMP="$(mktemp -d)"
    echo "Downloading tree-sitter CLI ${TS_VERSION} for ${arch}..."
    curl -fsSL "${TS_URL}" -o "${TS_TMP}/${TS_ASSET}"
    verify_sha256 "${TS_TMP}/${TS_ASSET}" "${TS_SHA256}"
    gunzip -c "${TS_TMP}/${TS_ASSET}" > "${TS_TMP}/tree-sitter"
    mkdir -p "${HOME}/.local/bin"
    install -m 755 "${TS_TMP}/tree-sitter" "${HOME}/.local/bin/tree-sitter"
    rm -rf "${TS_TMP}"
    echo "tree-sitter CLI installed: $("${HOME}/.local/bin/tree-sitter" --version)"
}

if ! command -v tree-sitter > /dev/null; then
    install_tree_sitter_cli
else
    echo "tree-sitter CLI already installed: $(tree-sitter --version)"
fi

# fd-find installs as 'fdfind' on Debian/Ubuntu; create 'fd' symlink for telescope.
if command -v fdfind > /dev/null && ! command -v fd > /dev/null; then
    mkdir -p "${HOME}/.local/bin"
    ln -sf "$(command -v fdfind)" "${HOME}/.local/bin/fd"
fi

# bat installs as 'batcat' on Debian/Ubuntu; create 'bat' symlink for consistency with mac.
if command -v batcat > /dev/null && ! command -v bat > /dev/null; then
    mkdir -p "${HOME}/.local/bin"
    ln -sf "$(command -v batcat)" "${HOME}/.local/bin/bat"
fi

# delta: git-delta is not packaged in apt; install .deb from GitHub release.
DELTA_VERSION="0.19.2"

install_delta() {
    case "$(uname -m)" in
        x86_64)
            DELTA_DEB="git-delta_${DELTA_VERSION}_amd64.deb"
            DELTA_SHA256="ea4f0222950ee750a3d38dd80d03bce4cee07a3f63928fc47548383bcaf23093"
            ;;
        aarch64)
            DELTA_DEB="git-delta_${DELTA_VERSION}_arm64.deb"
            DELTA_SHA256="0edc36cf514f1bd84becac3e94ee8ae9f8818c6a1f99f7b2ee67b362afa253d3"
            ;;
        *)
            echo "Unsupported architecture for delta: $(uname -m)" >&2
            return 1
            ;;
    esac
    DELTA_URL="https://github.com/dandavison/delta/releases/download/${DELTA_VERSION}/${DELTA_DEB}"
    DELTA_TMP="$(mktemp -d)"
    echo "Downloading delta ${DELTA_VERSION} for $(uname -m)..."
    curl -fsSL "${DELTA_URL}" -o "${DELTA_TMP}/${DELTA_DEB}"
    verify_sha256 "${DELTA_TMP}/${DELTA_DEB}" "${DELTA_SHA256}"
    sudo dpkg -i "${DELTA_TMP}/${DELTA_DEB}"
    rm -rf "${DELTA_TMP}"
}

if ! command -v delta > /dev/null; then
    install_delta
else
    echo "delta already installed: $(delta --version)"
fi

# Worktrunk: CLI for Git worktree management. Not packaged in apt; install
# statically-linked musl release from GitHub into ~/.local/bin.
WORKTRUNK_VERSION="0.85.1"

install_worktrunk() {
    case "$(uname -m)" in
        x86_64)
            WT_TARGET="x86_64-unknown-linux-musl"
            WT_SHA256="abda9cc2e5f1193d3634def3c4da0bddcfe00c5c223bd79824f3b4122c9b8122"
            ;;
        aarch64)
            WT_TARGET="aarch64-unknown-linux-musl"
            WT_SHA256="359e36e01b95b9ae4d52fef8ecc53d91b628a4e133a231dc636c990dd20c25fb"
            ;;
        *)
            echo "Unsupported architecture for worktrunk: $(uname -m)" >&2
            return 1
            ;;
    esac
    WT_URL="https://github.com/max-sixty/worktrunk/releases/download/v${WORKTRUNK_VERSION}/worktrunk-${WT_TARGET}.tar.xz"
    WT_TMP="$(mktemp -d)"
    echo "Downloading worktrunk ${WORKTRUNK_VERSION} for $(uname -m)..."
    curl -fsSL "${WT_URL}" -o "${WT_TMP}/worktrunk.tar.xz"
    verify_sha256 "${WT_TMP}/worktrunk.tar.xz" "${WT_SHA256}"
    tar -C "${WT_TMP}" -xJf "${WT_TMP}/worktrunk.tar.xz"
    mkdir -p "${HOME}/.local/bin"
    install -m 755 "${WT_TMP}/worktrunk-${WT_TARGET}/wt" "${HOME}/.local/bin/wt"
    install -m 755 "${WT_TMP}/worktrunk-${WT_TARGET}/git-wt" "${HOME}/.local/bin/git-wt"
    rm -rf "${WT_TMP}"
    echo "worktrunk installed: $("${HOME}/.local/bin/wt" --version)"
}

if ! command -v wt > /dev/null; then
    install_worktrunk
else
    echo "worktrunk already installed: $(wt --version)"
fi

# Node: required by Mason for basedpyright, jsonls, yamlls LSP servers.
# Install directly from official nodejs.org release tarball with SHA-256 verification
# instead of piping a remote NodeSource script to sudo bash.
# Non-fatal: ruff (Python linting) works without node; LSP servers install on first interactive launch.
NODE_VERSION="26.15.0"

install_node() {
    case "$(uname -m)" in
        x86_64)
            NODE_ARCH="x64"
            NODE_SHA256="8cca2e7a67e8e7d21ba7929638b18c5ad1c77a3229c1105b687dd1522b7c3fc6"
            ;;
        aarch64)
            NODE_ARCH="arm64"
            NODE_SHA256="9e5b85bcf94d014fa1790a3215f9d72974ad5832fa9f9b9459fa01d415fd30af"
            ;;
        *)
            echo "Unsupported architecture for node: $(uname -m)" >&2
            return 1
            ;;
    esac
    NODE_TARBALL="node-v${NODE_VERSION}-linux-${NODE_ARCH}.tar.xz"
    NODE_URL="https://nodejs.org/dist/v${NODE_VERSION}/${NODE_TARBALL}"
    NODE_TMP="$(mktemp -d)"
    echo "Downloading node ${NODE_VERSION} for $(uname -m)..."
    curl -fsSL "${NODE_URL}" -o "${NODE_TMP}/${NODE_TARBALL}"
    verify_sha256 "${NODE_TMP}/${NODE_TARBALL}" "${NODE_SHA256}"
    sudo tar -C /usr/local --strip-components=1 -xJf "${NODE_TMP}/${NODE_TARBALL}"
    rm -rf "${NODE_TMP}"
    echo "node installed: $(node --version)"
}

if ! command -v node > /dev/null; then
    install_node || true
else
    echo "node already installed: $(node --version)"
fi

# Install Pyenv
# POD_NAME check is to automatically skip pyenv when inside a k8s pod (generally not needed there).
PYENV_COMMIT="579480993cecb3f229444625cda43114795a02fa"  # v2.9.0

if [[ "${POD_NAME:=NONE}" == "NONE" ]] && [[ ! "${SKIP_PYENV:=0}" == "1"  ]] ; then
    sudo apt install --yes \
        `# the following are required for pyenv installs` \
        zlib1g-dev \
        libffi-dev \
        libssl-dev \
        `# the following are technically optional for pyenv installs, but not having them may cause problems:` \
        libbz2-dev \
        libsqlite3-dev \
        libncursesw5-dev \
        libreadline-dev \
        liblz-dev \
        lzma-dev \
        liblzma-dev

    echo "Checking for pyenv..."
    if [ ! -d "$HOME/.pyenv" ] ; then
        echo "Looks like pyenv is not installed, proceeding with install"
        git_clone_pinned "https://github.com/pyenv/pyenv.git" "${PYENV_COMMIT}" "${HOME}/.pyenv"
    else
        echo "pyenv seems to be installed"
    fi

    export PYENV_ROOT="$HOME/.pyenv"
    command -v pyenv >/dev/null || export PATH="$PYENV_ROOT/bin:$PATH"
    eval "$(pyenv init -)"

    pyenv install -s "${PY3_VERSION}"
    pyenv global "${PY3_VERSION}"

    pip install --upgrade "pip==${PIP_VERSION}"
    pip install --upgrade "pipx==${PIPX_VERSION}"
    pipx install "prek==${PREK_VERSION}"             # faster drop-in replacement for pre-commit
    pipx install "pre-commit==${PRE_COMMIT_VERSION}"  # keep pre-commit available for backwards compatibility
else
    # Fallback is mainly for Docker builds.
    echo "Proceeding with fallback Python 3 install."
    sudo apt install --yes python3 python3-dev
fi


# Starship: cross-shell prompt (replaces powerlevel10k). Not reliably packaged in
# apt; install statically-linked musl release from GitHub into ~/.local/bin.
STARSHIP_VERSION="1.28.0"

install_starship() {
    case "$(uname -m)" in
        x86_64)
            STARSHIP_TARGET="x86_64-unknown-linux-musl"
            STARSHIP_SHA256="fbb1a6b10f148b0cc7a174601430d0f29b80df2a115f2ab2cfc3b1c744df0e04"
            ;;
        aarch64)
            STARSHIP_TARGET="aarch64-unknown-linux-musl"
            STARSHIP_SHA256="d29296faadd11db877086492dca0a3e8bb042ddaf9c3501323102a35ea20a499"
            ;;
        *)
            echo "Unsupported architecture for starship: $(uname -m)" >&2
            return 1
            ;;
    esac
    STARSHIP_URL="https://github.com/starship/starship/releases/download/v${STARSHIP_VERSION}/starship-${STARSHIP_TARGET}.tar.gz"
    STARSHIP_TMP="$(mktemp -d)"
    echo "Downloading starship ${STARSHIP_VERSION} for $(uname -m)..."
    curl -fsSL "${STARSHIP_URL}" -o "${STARSHIP_TMP}/starship.tar.gz"
    verify_sha256 "${STARSHIP_TMP}/starship.tar.gz" "${STARSHIP_SHA256}"
    tar -C "${STARSHIP_TMP}" -xzf "${STARSHIP_TMP}/starship.tar.gz"
    mkdir -p "${HOME}/.local/bin"
    install -m 755 "${STARSHIP_TMP}/starship" "${HOME}/.local/bin/starship"
    rm -rf "${STARSHIP_TMP}"
    echo "starship installed: $("${HOME}/.local/bin/starship" --version | head -1)"
}

if ! command -v starship > /dev/null; then
    install_starship
else
    echo "starship already installed: $(starship --version | head -1)"
fi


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

# Workaround for a very specific instance where the oh-my-zsh installation post-install chsh does not work:
if [[ "$(whoami)" == "jovyan" ]] ; then
    sudo chsh -s /bin/zsh jovyan
fi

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
# Put ~/.local/bin on PATH so nvim-treesitter finds the tree-sitter CLI during presync.
echo "Pre-syncing neovim plugins (best-effort)..."
PATH="${HOME}/.local/bin:${PATH}" timeout 120 nvim --headless "+Lazy! restore" +qa 2>/dev/null || true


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
BAT_THEMES_DIR="$(PATH="${HOME}/.local/bin:${PATH}" bat --config-dir)/themes"
mkdir -p "${BAT_THEMES_DIR}"
cp dotfiles/config/bat/themes/iceberg.tmTheme "${BAT_THEMES_DIR}/iceberg.tmTheme"
PATH="${HOME}/.local/bin:${PATH}" bat cache --build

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

echo -e "\nAll done!"
echo "The prompt is now Starship (config: ~/.config/starship.toml). Requires a Nerd Font in your terminal."
echo -e "\n\nRunning zsh now..."

zsh
