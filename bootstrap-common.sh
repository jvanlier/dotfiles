#!/bin/bash
set -eu

# Pinned Git commits for Oh My Zsh and plugins (shared across Ubuntu and macOS).
export OMZ_COMMIT="c87fd60c1f296ba825432342cb9401d072ccff5d"
export ZSH_AUTOSUGGESTIONS_COMMIT="e52ee8ca55bcc56a17c828767a3f98f22a68d4eb"  # v0.7.1
export GIT_IT_ON_COMMIT="cba85dc9bed05a1039cfcfb0da10e8b7a1d3e57b"

TS=$(date +'%Y-%m-%dT%H-%M-%S')
export TS

install_python_and_prek() (
    local python_versions=(3.11 3.12 3.13 3.14)
    uv python install "${python_versions[@]}"
    uv python upgrade "${python_versions[@]}"

    # Pin the wheels attested to prek commit 1832213e1560131685110d2294c112390a6f2a72 (v0.6.1).
    # Verify the wheel itself so a moved tag cannot change what gets installed.
    local platform wheel_tag wheel_path sha256 wheel wheel_dir tmp
    platform="$(uname -s)-$(uname -m)"
    case "${platform}" in
        Darwin-arm64)
            wheel_tag="macosx_11_0_arm64"
            wheel_path="68/c3/8315ad2cadd6db3f6adf00a16a47603fc680e601a3318b2bbf579f1f07bc"
            sha256="4b5b1704fb84e0ad9a0956dd684b91339ed0961f363fe2174868e2e3e35ea80a"
            ;;
        Darwin-x86_64)
            wheel_tag="macosx_10_12_x86_64"
            wheel_path="e1/3e/edb7732d3f9873c6280e7e8bbe9610a9d588593fe48d1368da68df34118f"
            sha256="489bed0066de395236e1282575572c192807e94753518f0c71adb286792eccf7"
            ;;
        Linux-aarch64)
            wheel_tag="manylinux2014_aarch64.manylinux_2_17_aarch64.musllinux_1_1_aarch64"
            wheel_path="69/97/55c5fecf5480c5b4db97d5c269087566bd0ecef89a3e706db97f959fb309"
            sha256="e03b84d5cff7dfe41a407fe6cdd5be35babc0198e8acc33864a1cc79d4021ff1"
            ;;
        Linux-x86_64)
            wheel_tag="manylinux2014_x86_64.manylinux_2_17_x86_64"
            wheel_path="39/49/8f0973ac4aa6bffa8dd16322c4aad90a752594734d23ce845363985c1465"
            sha256="616db4fe4ba0f2d9e84a8993dde35ea772210e878bf037ee4c7bc4fc447d32bd"
            ;;
        *)
            echo "Unsupported platform for prek: ${platform}" >&2
            return 1
            ;;
    esac

    wheel="prek-0.6.1-py3-none-${wheel_tag}.whl"
    # uv records the wheel path for future tool upgrades, so keep it out of /tmp.
    wheel_dir="${XDG_DATA_HOME:-${HOME}/.local/share}/dotfiles/wheels"
    if [[ ! -f "${wheel_dir}/${wheel}" ]] || ! verify_sha256 "${wheel_dir}/${wheel}" "${sha256}"; then
        mkdir -p "${wheel_dir}"
        tmp="$(mktemp -d "${wheel_dir}/.download.XXXXXX")"
        trap 'rm -rf -- "${tmp}"' EXIT
        curl -fsSL "https://files.pythonhosted.org/packages/${wheel_path}/${wheel}" -o "${tmp}/${wheel}"
        verify_sha256 "${tmp}/${wheel}" "${sha256}"
        mv -f "${tmp}/${wheel}" "${wheel_dir}/${wheel}"
    fi
    uv tool install --managed-python "${wheel_dir}/${wheel}"
)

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
