#!/bin/bash
set -eu

export PY3_VERSION="3.14.6"

# Pinned PyPI tool versions (shared across Ubuntu and macOS bootstraps).
export PIP_VERSION="26.3.1"
export PIPX_VERSION="1.21.3"
export PREK_VERSION="0.6.1"
export PRE_COMMIT_VERSION="4.7.0"

# Pinned Git commits for Oh My Zsh and plugins (shared across Ubuntu and macOS).
export OMZ_COMMIT="c87fd60c1f296ba825432342cb9401d072ccff5d"
export ZSH_AUTOSUGGESTIONS_COMMIT="e52ee8ca55bcc56a17c828767a3f98f22a68d4eb"  # v0.7.1
export GIT_IT_ON_COMMIT="cba85dc9bed05a1039cfcfb0da10e8b7a1d3e57b"

# Build CPython optimized for this machine (PGO + LTO + native arch).
# Note: -march=native produces a non-portable binary, fine for a personal machine.
export PYTHON_CONFIGURE_OPTS='--enable-optimizations --with-lto' PYTHON_CFLAGS='-march=native -mtune=native'
export PROFILE_TASK='-m test.regrtest --pgo -j0'
TS=$(date +'%Y-%m-%dT%H-%M-%S')
export TS

install_tmux_config() {
    local config="${HOME}/.tmux.conf"
    if [ -f "${config}" ] && ! cmp -s dotfiles/.tmux.conf "${config}"; then
        echo "Backing up existing tmux config to ${config}.bak.${TS}"
        cp -p "${config}" "${config}.bak.${TS}"
    fi
    install -m 644 dotfiles/.tmux.conf "${config}"
}

# Verify a downloaded file against an expected SHA-256 hex digest.
# Uses sha256sum on Linux and falls back to shasum -a 256 on macOS.
verify_sha256() {
    local file="$1" expected="$2"
    if command -v sha256sum > /dev/null 2>&1; then
        printf '%s  %s\n' "${expected}" "${file}" | sha256sum -c -
    else
        printf '%s  %s\n' "${expected}" "${file}" | shasum -a 256 -c -
    fi
}

# Shallow-clone a Git repository pinned to an exact 40-char commit SHA.
git_clone_pinned() {
    local url="$1" commit="$2" dest="$3"
    mkdir -p "${dest}"
    git -C "${dest}" init -q
    git -C "${dest}" remote add origin "${url}"
    git -C "${dest}" fetch --depth 1 origin "${commit}"
    git -C "${dest}" checkout -q FETCH_HEAD
}
