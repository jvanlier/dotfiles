#!/usr/bin/env bash
set -eu

if [[ $# -gt 1 || ( $# -eq 1 && "$1" != --apply ) ]]; then
    echo "Usage: $0 [--apply]" >&2
    exit 2
fi

if [[ "${HOME}" != /* || "${HOME}" == / ]]; then
    echo "Refusing cleanup without a valid home directory." >&2
    exit 1
fi

pyenv_root="${HOME}/.pyenv"
legacy_pipx_home="${HOME}/.local/pipx"
pipx_home="${HOME}/.local/share/pipx"
if [[ "${PYENV_ROOT:-${pyenv_root}}" != "${pyenv_root}" ||
      ( -n "${PIPX_HOME:-}" && "${PIPX_HOME}" != "${legacy_pipx_home}" && "${PIPX_HOME}" != "${pipx_home}" ) ||
      "${XDG_DATA_HOME:-${HOME}/.local/share}" != "${HOME}/.local/share" ]]; then
    echo "Custom pyenv or pipx data paths detected. Clean them up manually." >&2
    exit 1
fi

shopt -s nullglob dotglob
pipx_envs=("${legacy_pipx_home}/venvs/"*/ "${pipx_home}/venvs/"*/)
if (( ${#pipx_envs[@]} )); then
    echo "Uninstall or migrate these pipx environments before cleanup:" >&2
    printf '  %s\n' "${pipx_envs[@]}" >&2
    exit 1
fi

export PATH="${HOME}/.local/bin:${PATH}"
for version in 3.11 3.12 3.13 3.14; do
    if ! uv python find --managed-python "${version}" > /dev/null; then
        echo "Run the uv-based bootstrap before removing the old Python versions." >&2
        exit 1
    fi
done

tools="$(uv tool list)"
if ! grep -q '^prek ' <<< "${tools}"; then
    echo "Install prek with the uv-based bootstrap before cleanup." >&2
    exit 1
fi

for formula in pyenv pipx; do
    if command -v brew > /dev/null && brew list --formula --versions "${formula}" > /dev/null; then
        echo "Uninstall Homebrew formula: ${formula}"
        if [[ "${1:-}" == --apply ]]; then
            brew uninstall --formula "${formula}"
        fi
    fi
done

for directory in "${pyenv_root}" "${legacy_pipx_home}" "${pipx_home}"; do
    if [[ -e "${directory}" || -L "${directory}" ]]; then
        echo "Remove ${directory}"
        if [[ "${1:-}" == --apply ]]; then
            rm -rf -- "${directory}"
        fi
    fi
done

if [[ "${1:-}" != --apply ]]; then
    echo "Preview only. Rerun with --apply to remove the listed installations."
fi
