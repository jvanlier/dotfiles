dotfiles
========

My dotfiles for a nice and consistent terminal and Neovim experience on macOS and Linux.

## Usage

On mac:

```sh
./bootstrap-mac.sh
```

On Debian or Ubuntu:

```sh
./bootstrap-ubuntu.sh
```

On macOS, the bootstrap installs [uv](https://docs.astral.sh/uv/) through Homebrew.
If you previously installed standalone `uv` and `uvx` in `~/.local/bin`, move those
binaries off your `PATH` after installing the Homebrew formula. Leave uv's data
directories intact so Homebrew's `uv` can reuse your tools and Python installs.
On Linux, the bootstrap ensures the checksum-pinned releases of `uv` and `uvx` are
installed in `~/.local/bin`, regardless of other versions on `PATH`.
The bootstrap installs Python 3.11, 3.12, 3.13, and 3.14, and upgrades each to the latest
patch release supported by the installed uv. It also installs [`prek`](https://github.com/j178/prek)
from a checksum-pinned wheel using uv-managed Python. `prek` reads the existing
`.pre-commit-config.yaml`. For projects, use `uv sync` and `uv run` rather than relying
on a globally selected Python.

### Remove the old pyenv and pipx setup

1. In your existing shell, run `pipx uninstall prek` if the old bootstrap
   installed it, so uv can take over the command. If `pre-commit` is still installed,
   remove it with `pipx uninstall pre-commit` or `uv tool uninstall pre-commit`,
   depending on how you installed it. If you're replacing Poetry with uv, run
   `pipx uninstall poetry` to remove the old Poetry CLI.
   Check `pipx list` for other tools. Uninstall any you no longer need and move
   any you want to keep to uv (`pipx uninstall TOOL`, then `uv tool install TOOL`).
2. Rerun the bootstrap for your platform and open a new terminal.
3. Run `bash cleanup-legacy-python.sh` to preview, then
   `bash cleanup-legacy-python.sh --apply` to remove the listed installations.

Cleanup refuses to run while pipx environments remain or the uv replacements are
missing. It uninstalls Homebrew's pyenv and pipx formulas if present and deletes
`~/.pyenv` (including its Python versions) and the old pipx data directories.
Project virtual environments that point to an old interpreter may need to be
recreated with uv. The script does not edit custom shell startup files or remove
system Python or pipx packages installed by other package managers.


## Shell prompt

Starship uses an Iceberg palette matching Neovim, Bat, and Git diffs, with colors from
[iceberg.vim](https://github.com/cocopon/iceberg.vim). The segmented prompt keeps its
existing layout and uses a cool slate-to-cyan progression (`#1e2132` → `#2a3158` →
`#444b71` → `#84a0c6` → `#89b8c2`), reserving warm accents for prompt status.

Both bootstraps deploy `dotfiles/config/starship.toml`. To apply only the prompt config:

```sh
cp dotfiles/config/starship.toml ~/.config/starship.toml
```

The next prompt uses the new colors. Terminal background and application interface
colors are configured separately in your terminal application.

## tmux

Both bootstraps install `dotfiles/.tmux.conf` to `~/.tmux.conf`, backing up any
existing config that differs. It enables true color for terminals reporting
`xterm-256color` (including over SSH) and gives the status bar Iceberg colors.
For a running tmux server, run `tmux source-file ~/.tmux.conf`, then detach and
reattach to pick up the terminal capability change.

## Git

The bootstrap deploys global Git attributes to `~/.config/git/attributes` (including
Markdown-aware diff hunk headers for `*.md` files) and global Git ignore rules to
`~/.config/git/ignore` (including `.pi/mcp.json` and `**/.claude/settings.local.json`).
Git's generic diff heuristic can choose
unrelated prose instead of nearby Markdown headings; the attributes rule gives the `delta` pager
useful section context when rendering diffs. The bootstrap also deploys a custom `iceberg`
syntax theme (`dotfiles/config/bat/themes/iceberg.tmTheme`, built with `bat cache --build`)
shared by Bat and Delta, matching the Iceberg theme used by Neovim. File names, hunk
markers, line numbers, and Delta's existing boxes and lines use Iceberg's cyan
`#89b8c2`. This affects diff presentation only; repository-local attributes can override it.

## Worktrunk

Both bootstraps install [Worktrunk](https://worktrunk.dev) (`wt`) — via Homebrew on macOS
and the statically-linked GitHub release binary (`~/.local/bin/wt`) on Debian/Ubuntu — and
deploy `dotfiles/config/worktrunk/config.base.toml` to
`~/.config/worktrunk/config.base.toml`. `dotfiles/.zshrc` exports
`WORKTRUNK_SYSTEM_CONFIG_PATH="${HOME}/.config/worktrunk/config.base.toml"` and loads the
`wt` shell integration automatically when `wt` is on `PATH`, leaving
`~/.config/worktrunk/config.toml` untouched for machine-local overrides and `[projects.*]`
entries.

The base config sets sibling worktree paths and a `[pre-start]` hook (`pi-mcp`) that,
when `<bare-root>/.pi/mcp.json` exists in a bare-layout repository, symlinks
`<worktree>/.pi/mcp.json` to it — sharing Pi's project-level MCP config across worktrees
without creating `.pi/` in repos that don't use it or overwriting tracked `.pi/mcp.json`
files. Because `pre-start` only runs on worktree creation, run `wt hook pre-start` in
existing worktrees to create the symlink there.

## Neovim

Config is deployed to `~/.config/nvim/` from `dotfiles/config/nvim/`.

Plugin manager: [lazy.nvim](https://github.com/folke/lazy.nvim) - auto-installs on first launch.

**LSP servers** are installed by [Mason](https://github.com/mason-org/mason.nvim) on first interactive launch: basedpyright, ruff, lua_ls, jsonls, yamlls.
Node.js is required for basedpyright, jsonls, and yamlls. The bootstrap installs it via NodeSource.
If that fails (network restrictions), ruff still works without node.

**Python debugging:** Launch Neovim from the project root. The debugger uses uv to run
`debugpy` without adding it to the project's dependencies.

**Linux only:** `fd-find` installs as `fdfind`; the bootstrap creates a `~/.local/bin/fd` symlink for telescope.

### Key bindings (leader = Space)

| Key           | Action                       |
|---------------|------------------------------|
| `<leader>ff`  | Find files                   |
| `<leader>fg`  | Live grep                    |
| `<leader>fb`  | Buffers                      |
| `<leader>e`   | Toggle file tree             |
| `<leader>xx`  | Diagnostics panel            |
| `<leader>db`  | Toggle breakpoint            |
| `<leader>dc`  | Start / continue debug       |
| `<leader>du`  | Toggle debug UI              |
| `gd`          | Goto definition              |
| `K`           | Hover docs                   |
| `<leader>cf`  | Format buffer                |
| `s` / `S`     | Flash jump / treesitter jump |
| `<C-h/j/k/l>` | Window navigation            |

### First launch checklist

1. Open `nvim` - if plugins are missing or errors appear, run `:Lazy sync` and restart.
2. Run `:Mason` to verify LSP server installation.
3. Run `:checkhealth` to diagnose issues.
4. Treesitter parsers build in the background on first launch (needs the `tree-sitter`
   CLI, installed by bootstrap). If any are missing, run `:TSUpdate` or `:TSInstall python`.


## Rectangle (macOS window manager)

`bootstrap-mac.sh` installs Rectangle and deploys a fixed set of window-snapping shortcuts
(halves, corners, maximise, next/previous display), optimized for the Kinesis Advantage 2
keyboard layout. The bootstrap wipes Rectangle's prefs domain first, so only these shortcuts
are bound — all other Rectangle actions stay unbound.

To change them: edit a binding in Rectangle's Settings, then read the new value with
`defaults read com.knollsoft.Rectangle <action>` and update the matching line in `bootstrap-mac.sh`.

## Caps Lock → Escape (macOS)

Set manually via **System Settings → Keyboard → Keyboard Shortcuts → Modifier Keys**:
set the Caps Lock key to Escape. This persists across reboots. Not scripted because the
underlying pref key is keyboard-specific (embeds the keyboard's vendor/product ID).
`bootstrap-mac.sh` prints a reminder of this step at the end.

## Known issues

- Neovim icons require a full Nerd Font. Set iTerm2 terminal font to **JetBrainsMono Nerd Font** (installed by bootstrap): Profiles → Text → Font. Starship's prompt glyphs also need a Nerd Font.
- On arm64 Linux, the bootstrap automatically installs the `nvim-linux-arm64.tar.gz` tarball.

## Herdr (macOS)

`bootstrap-mac.sh` installs the [Herdr](https://herdr.dev) app (Homebrew cask `herdr-app`)
and, if missing, herdr-core (`hc`) via the official installer. Both update themselves after that.

Herdr uses `my-main`, a copy of its standard layout that doesn't fade unfocused panes
(`"veil": 0` instead of `0.15`). Herdr replaces its own layouts on every start, so the
fade can only be turned off in a copy. The copy doesn't get Herdr's layout updates;
re-clone with `herdr-app do layout.clone '{"name":"main","as":"my-main"}'` and set
`veil` again to pick them up. The spaces sidebar is unchanged, consistent with the mobile app.

`Cmd` + arrow focuses the adjacent split pane instead of `Cmd` + `Option` + arrow.
`Cmd` + `Option` + `Shift` + arrow still swaps panes. In terminals, use `Ctrl+A` and
`Ctrl+E` for start and end of line instead of `Cmd+Left` and `Cmd+Right`.

The macOS bootstrap copies `dotfiles/config/herdr-app/keys.json` to
`~/.config/herdr-app/keys.json`, replacing any existing keymap. Herdr reloads the file
live and does not merge new default shortcuts into customized keymaps on upgrade.
It also copies `dotfiles/config/herdr-app/layouts/my-main.json` and switches to it
if Herdr is open; otherwise switch with `Ctrl+Shift+L`.

Not set up by `bootstrap-ubuntu.sh`: that one targets headless machines and the Docker CI.
