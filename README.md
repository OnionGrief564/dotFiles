# dotFiles

Personal shell, editor, and terminal configuration for Linux/WSL and Windows.

## File layout

| Repo path | Destination | Platform |
| --- | --- | --- |
| `bashrc` | `~/.bashrc` | Linux/WSL |
| `zshrc` | `~/.zshrc` | Linux/WSL |
| `.gitconfig` | `~/.gitconfig` | Linux/WSL |
| `config.fish` | `~/.config/fish/config.fish` | Linux/WSL |
| `tmux.conf` | `~/.tmux.conf` | Linux/WSL |
| `jj-config.toml` | `~/.config/jj/config.toml` | Linux/WSL |
| `nvim/` | `~/.config/nvim` | Linux/WSL |
| `windows/profile.ps1` | `$PROFILE` | Windows |
| `nvim/` | `%LOCALAPPDATA%\nvim` | Windows |
| `jj-config.toml` | `%APPDATA%\jj\config.toml` | Windows |
| `vscode.json` | `%APPDATA%\Code\User\settings.json` | Windows (opt-in) |
| `windows/windows_terminal_settings.json` | Windows Terminal `settings.json` | Windows (opt-in) |
| `vimium-options.json` | Vimium extension options (manual import) | Browser |
| `ai/AGENTS.md` | `~/.claude/CLAUDE.md` | Claude Code |
| `ai/AGENTS.md` | `~/.codex/AGENTS.md` | Codex |
| `ai/AGENTS.md` | `~/.config/opencode/AGENTS.md` | OpenCode (Linux/WSL & Windows) |

The repo is also symlinked to `~/.dotfiles` on Linux/WSL; scripts and
`tmux.conf` reference it from there.

## Install

### Linux / WSL

```bash
./scripts/install.sh --dry-run              # preview actions (default)
./scripts/install.sh --apply                # install everything
./scripts/install.sh --only links,nvim --apply
./scripts/install.sh --only ai --root /tmp/test-home --apply  # isolated target
```

Both installers are read-only dry-runs by default. Pass `--apply` (Bash) or
`-Apply` (PowerShell) to change files. Use `--root` / `-Root` to target a
different home directory, for example in tests or a sandbox.

Components: `packages`, `links`, `ai`, `ai-instructions`, `ai-skills`,
`ai-plugins`, `ai-mcp`, `zsh`, `tmux`, `nvim`.
Existing files are backed up to `<path>.bak.<timestamp>` before being replaced.

### Windows

```powershell
./scripts/install.ps1 -DryRun
./scripts/install.ps1 -Apply
./scripts/install.ps1 -Only profile,nvim -Apply
./scripts/install.ps1 -Only ai -Root C:\Temp\test-home -Apply
./scripts/install.ps1 -IncludeApps -Apply  # also link VSCode / Windows Terminal settings
```

Creating symlinks requires Developer Mode or an elevated shell; the script
falls back to copying if symlinks are unavailable.

## AI harness configs

The `ai/` folder holds shared and harness-specific AI files. See
[`ai/README.md`](ai/README.md) for the full layout and manifest formats.

- `ai/AGENTS.md` — shared global instructions. The installers symlink it to
  each harness's global file (`~/.claude/CLAUDE.md`, `~/.codex/AGENTS.md`,
  `~/.config/opencode/AGENTS.md`).
- `ai/skills/` — shared skills. Linked into every harness's skills folder.
- `ai/claude/`, `ai/codex/`, `ai/opencode/` — harness-only skills, plugin
  lists, and MCP server definitions.

Skills are linked only when listed in the matching `approved-skills.txt`
allowlist. Plugins and MCP entries are merged into the existing local
config files, so machine settings and secrets stay local. Codex uses marked
blocks inside `~/.codex/config.toml`. Keep secrets, auth commands, bundled
plugin caches, and machine paths out of Git. Add a skill only after the
`skill-inspector` gate passes and then add it to the allowlist.

## Lint

```bash
./scripts/lint.sh
```

Runs whichever of `shellcheck`, `shfmt`, `stylua`, `luacheck`, and
`PSScriptAnalyzer` are installed.
