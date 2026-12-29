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

The script links each config in this order:

1. Symbolic link (needs Developer Mode or an elevated shell).
2. Junction for folders, hard link for files (no special rights needed; same drive only).
3. Copy (last resort).

A plain copy that already matches its source is upgraded to a link when one is
available. Hard links can break when a tool replaces the file (for example
`git pull` or an editor that saves by rename). Run the script again to restore
the link.

The script works on Windows PowerShell 5.1 and PowerShell 7+. The `profile`
component installs `windows/profile.ps1` for both shells (`Documents\WindowsPowerShell`
and `Documents\PowerShell`).

## AI harness configs

The `ai/` folder holds shared and harness-specific AI files. See
[`ai/README.md`](ai/README.md) for the full layout and manifest formats.

- `ai/AGENTS.md` — shared global instructions. The installers symlink it to
  each harness's global file (`~/.claude/CLAUDE.md`, `~/.codex/AGENTS.md`,
  `~/.config/opencode/AGENTS.md`).
- `ai/REVIEW.md` — global review rules. The installers symlink it to
  `~/.claude/REVIEW.md`.
- `ai/skills/` — shared skills. Linked into every harness's skills folder.
- `ai/claude/`, `ai/codex/`, `ai/opencode/` — harness-only skills, plugin
  lists, and MCP server definitions.
- `skillspector` — CLI used by the `skill-inspector` gate. Install it with
  `uv tool install --python 3.13 git+https://github.com/NVIDIA/skillspector.git`
  or use the helper script:

```bash
./scripts/install-skillspector.sh            # preview (dry-run)
./scripts/install-skillspector.sh --apply    # install
```

```powershell
./scripts/install-skillspector.ps1           # preview (dry-run)
./scripts/install-skillspector.ps1 -Apply    # install
```

Skills are linked only when listed in the matching `approved-skills.txt`
allowlist. Plugins and MCP entries are merged into the existing local
config files, so machine settings and secrets stay local. Codex uses marked
blocks inside `~/.codex/config.toml`. Keep secrets, auth commands, bundled
plugin caches, and machine paths out of Git. Add a skill only after the
`skill-inspector` gate passes and then add it to the allowlist.

### browser-use

The `browser-use` skill lives in `ai/skills/browser-use/` and is listed in
`ai/approved-skills.txt`. Install the pinned CLI with:

```bash
uv tool install browser-use==1.0.12
```

Link the skill with the dotfiles installer. There is no need to run
`browser-use skill install`:

```bash
./scripts/install.sh --only ai-skills --apply
```

```powershell
./scripts/install.ps1 -Only ai-skills -Apply
```

To connect the CLI to your own Chrome or Brave browser:

1. Open `chrome://inspect/#remote-debugging` in that browser.
2. Tick **Allow remote debugging for this browser instance**.
3. Run `browser-use --reload`, then any `browser-use` command.
4. Click **Allow** on the browser's **Allow remote debugging?** dialog.

If the attach fails, run `browser-use --doctor` and follow its output. Without
your browser attached, the CLI runs its own Chromium on a temp profile.
`browser-use --reload` closes it and restarts the daemon.

## Lint

```bash
./scripts/lint.sh
```

Runs whichever of `shellcheck`, `shfmt`, `stylua`, `luacheck`, and
`PSScriptAnalyzer` are installed.

Enable the Qlty pre-push hook that auto-fixes and checks before pushing:

```bash
git config core.hooksPath .githooks
```
