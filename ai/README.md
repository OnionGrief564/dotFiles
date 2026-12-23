# AI harness files

This folder keeps shared and harness-specific AI files in one place.

## Layout

| Repo path | Harness | Installed as | Method |
| --- | --- | --- | --- |
| `ai/AGENTS.md` | Claude Code | `~/.claude/CLAUDE.md` | symlink |
| `ai/AGENTS.md` | Codex | `~/.codex/AGENTS.md` | symlink |
| `ai/AGENTS.md` | OpenCode | `~/.config/opencode/AGENTS.md` | symlink |
| `ai/REVIEW.md` | Claude Code | `~/.claude/REVIEW.md` | symlink |
| `ai/skills/<name>/` | All | `<harness>/skills/<name>` | symlink |
| `ai/claude/skills/<name>/` | Claude Code | `~/.claude/skills/<name>` | symlink |
| `ai/codex/skills/<name>/` | Codex | `~/.codex/skills/<name>` | symlink |
| `ai/opencode/skills/<name>/` | OpenCode | `~/.config/opencode/skills/<name>` | symlink |
| `ai/claude/plugins.json` | Claude Code | `~/.claude/settings.json` | merge top-level keys |
| `ai/claude/mcp.json` | Claude Code | `~/.claude.json` | merge into `mcpServers` |
| `ai/codex/plugins.toml` | Codex | `~/.codex/config.toml` | managed block |
| `ai/codex/mcp.toml` | Codex | `~/.codex/config.toml` | managed block |
| `ai/opencode/plugins.json` | OpenCode | `~/.config/opencode/opencode.json` | merge top-level keys |
| `ai/opencode/mcp.json` | OpenCode | `~/.config/opencode/opencode.json` | merge into `mcp` |

Shared files live at the top of `ai/`. Files that only one harness uses
live in that harness folder (`ai/claude/`, `ai/codex/`, `ai/opencode/`).

Skill linking uses allowlists:

- `ai/approved-skills.txt` for shared `ai/skills/`
- `ai/claude/approved-skills.txt` for Claude-only skills
- `ai/codex/approved-skills.txt` for Codex-only skills
- `ai/opencode/approved-skills.txt` for OpenCode-only skills

Each line is one skill directory name. Comment lines start with `#`.
Directories not listed are skipped.

## Manifest formats

Claude plugins (`ai/claude/plugins.json`) is a JSON object. Its top-level
keys are merged into `~/.claude/settings.json`. Nested objects such as `env`
are merged key by key, so existing values stay:

```json
{
  "env": {
    "CLAUDE_CODE_AUTO_MODE_MODEL": "opencode-go/claude-haiku-5-5",
    "CLAUDE_CODE_AUTO_MODE_SERVER": "0",
    "CLAUDE_CODE_WEBSEARCH_USE_CCR_PROXY": "0",
    "CLAUDE_CODE_WEBFETCH_USE_CCR_PROXY": "0"
  },
  "enabledPlugins": {
    "my-plugin@my-marketplace": true
  },
  "extraKnownMarketplaces": {
    "my-marketplace": {
      "source": {
        "source": "git",
        "url": "https://github.com/example/my-marketplace.git"
      }
    }
  }
}
```

Claude MCP (`ai/claude/mcp.json`) maps server names to Claude MCP configs:

```json
{
  "my-server": {
    "command": "npx",
    "args": ["-y", "some-mcp-server"]
  }
}
```

OpenCode plugins (`ai/opencode/plugins.json`) uses the top-level `plugin`
array:

```json
{
  "plugin": ["some-plugin@1.2.3"]
}
```

OpenCode MCP (`ai/opencode/mcp.json`) maps server names to OpenCode MCP
configs:

```json
{
  "my-server": {
    "type": "local",
    "command": ["npx", "-y", "some-mcp-server"],
    "enabled": true
  }
}
```

Codex files are raw TOML tables. They are written into a marked block in
`~/.codex/config.toml`:

```toml
[mcp_servers.my_server]
command = "npx"
args = ["-y", "some-mcp-server"]
```

Use unique server and plugin names. Do not repeat tables already defined
outside the managed block.

## Rules

- Keep secrets out of Git. Use env vars or a local untracked file.
- Keep machine-specific paths, auth commands, hooks, and bundled
  marketplace caches local. For example, Codex's `node_repl` server and
  bundled desktop plugins stay in `~/.codex/config.toml`.
- Add a skill only after the `skill-inspector` gate passes. Then add its
  directory name to the matching `approved-skills.txt` allowlist.
- Manifest writes refuse symlink targets and stay inside the `--root` /
  `-Root` directory when one is set.
- Codex config is also updated by the Codex app. The installer only touches
  its own marked blocks. Malformed or duplicate markers stop the merge.
  Back up local config before major changes.

## Install

```bash
./scripts/install.sh --only ai --dry-run        # read-only preview (default)
./scripts/install.sh --only ai --apply
./scripts/install.sh --only ai-skills --apply
./scripts/install.sh --only ai-plugins,ai-mcp --apply
./scripts/install.sh --only ai --root /tmp/test-home --apply  # isolated test
```

On Windows, use `install.ps1` with `-Apply`, `-DryRun`, and `-Root`.

AI components: `ai` (all), `ai-instructions`, `ai-skills`, `ai-plugins`,
`ai-mcp`.
