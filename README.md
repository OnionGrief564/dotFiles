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

The repo is also symlinked to `~/.dotfiles` on Linux/WSL; scripts and
`tmux.conf` reference it from there.

## Install

### Linux / WSL

```bash
./scripts/install.sh --dry-run        # preview actions
./scripts/install.sh                  # install everything
./scripts/install.sh --only links,nvim
```

Components: `packages`, `links`, `zsh`, `tmux`, `nvim`.
Existing files are backed up to `<path>.bak.<timestamp>` before being replaced.

### Windows

```powershell
./scripts/install.ps1 -DryRun
./scripts/install.ps1
./scripts/install.ps1 -Only profile,nvim
./scripts/install.ps1 -IncludeApps    # also link VSCode / Windows Terminal settings
```

Creating symlinks requires Developer Mode or an elevated shell; the script
falls back to copying if symlinks are unavailable.

## Lint

```bash
./scripts/lint.sh
```

Runs whichever of `shellcheck`, `shfmt`, `stylua`, `luacheck`, and
`PSScriptAnalyzer` are installed.
