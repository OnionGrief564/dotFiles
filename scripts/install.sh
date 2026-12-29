#!/usr/bin/env bash
set -euo pipefail

# Symlink-based dotfiles installer for Linux / WSL.
#
# Usage:
#   scripts/install.sh [--only component1,component2] [--root dir] [--apply]
#
# The default mode is a read-only dry-run. Pass --apply to change files.
# Use --root <dir> to target a different home directory, e.g. for tests.
#
# Components: packages, links, ai, ai-instructions, ai-skills, ai-plugins,
#             ai-mcp, zsh, tmux, nvim

DOTFILES_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
DRY_RUN=true
ONLY=""
ROOT_DIR=""
TARGET_HOME="$HOME"

usage() {
	cat <<'EOF'
Usage: install.sh [options]

Options:
  --only <list>   Comma-separated components to install:
                  packages,links,ai,ai-instructions,ai-skills,
                  ai-plugins,ai-mcp,zsh,tmux,nvim
                  (default: all components)
  --root <dir>    Target <dir> instead of $HOME (for isolated tests)
  --apply         Apply changes (default is a read-only dry-run preview)
  --dry-run       Print actions without executing them (default)
  -h, --help      Show this help
EOF
}

while [[ $# -gt 0 ]]; do
	case "$1" in
	--only)
		if [[ $# -lt 2 || -z $2 || $2 == -* ]]; then
			echo "Missing value for --only" >&2
			exit 1
		fi
		ONLY="$2"
		shift 2
		;;
	--only=*)
		ONLY="${1#*=}"
		if [[ -z $ONLY ]]; then
			echo "Missing value for --only" >&2
			exit 1
		fi
		shift
		;;
	--root)
		if [[ $# -lt 2 || -z $2 || $2 == -* ]]; then
			echo "Missing value for --root" >&2
			exit 1
		fi
		ROOT_DIR="$2"
		shift 2
		;;
	--root=*)
		ROOT_DIR="${1#*=}"
		if [[ -z $ROOT_DIR ]]; then
			echo "Missing value for --root" >&2
			exit 1
		fi
		shift
		;;
	--apply)
		DRY_RUN=false
		shift
		;;
	--dry-run)
		DRY_RUN=true
		shift
		;;
	-h | --help)
		usage
		exit 0
		;;
	*)
		echo "Unknown option: $1" >&2
		usage >&2
		exit 1
		;;
	esac
done

if [[ -n $ROOT_DIR ]]; then
	TARGET_HOME="$ROOT_DIR"
	export HOME="$TARGET_HOME"
	export XDG_CONFIG_HOME="$TARGET_HOME/.config"
	export XDG_DATA_HOME="$TARGET_HOME/.local/share"
	export XDG_CACHE_HOME="$TARGET_HOME/.cache"
	export XDG_STATE_HOME="$TARGET_HOME/.local/state"
fi

should_run() {
	[[ -z $ONLY ]] && return 0
	[[ ",$ONLY," == *",$1,"* ]]
}

should_run_ai_part() {
	[[ -z $ONLY ]] && return 0
	[[ ",$ONLY," == *",ai,"* || ",$ONLY," == *",$1,"* ]]
}

run() {
	if $DRY_RUN; then
		printf '[dry-run] %s\n' "$*"
	else
		"$@"
	fi
}

timestamp() {
	date +%Y%m%d%H%M%S
}

# Back up an existing path, then symlink src -> dest.
link_path() {
	local src="$1"
	local dest="$2"

	if [[ -L $dest && "$(readlink "$dest")" == "$src" ]]; then
		echo "  ok: $dest -> $src"
		return 0
	fi

	if [[ -e $dest || -L $dest ]]; then
		local backup
		backup="${dest}.bak.$(timestamp)"
		echo "  backup: $dest -> $backup"
		run mv "$dest" "$backup"
	fi

	run mkdir -p "$(dirname -- "$dest")"
	echo "  link: $dest -> $src"
	run ln -s "$src" "$dest"
}

install_packages() {
	echo "[*] Installing system packages"
	if [[ -n $ROOT_DIR ]]; then
		echo "  skip: --root mode leaves system packages unchanged"
		return 0
	fi
	run sudo apt-get update -y
	run sudo apt-get install -y \
		curl git zsh tmux unzip build-essential \
		ripgrep fd-find fzf
}

install_links() {
	echo "[*] Linking dotfiles from $DOTFILES_DIR"
	link_path "$DOTFILES_DIR" "$TARGET_HOME/.dotfiles"
	link_path "$DOTFILES_DIR/bashrc" "$TARGET_HOME/.bashrc"
	link_path "$DOTFILES_DIR/zshrc" "$TARGET_HOME/.zshrc"
	link_path "$DOTFILES_DIR/.gitconfig" "$TARGET_HOME/.gitconfig"
	link_path "$DOTFILES_DIR/tmux.conf" "$TARGET_HOME/.tmux.conf"
	link_path "$DOTFILES_DIR/config.fish" "$TARGET_HOME/.config/fish/config.fish"
	link_path "$DOTFILES_DIR/jj-config.toml" "$TARGET_HOME/.config/jj/config.toml"
	link_path "$DOTFILES_DIR/nvim" "$TARGET_HOME/.config/nvim"
}

install_ai_instructions() {
	echo "[*] Linking AI harness instructions"
	link_path "$DOTFILES_DIR/ai/AGENTS.md" "$TARGET_HOME/.claude/CLAUDE.md"
	link_path "$DOTFILES_DIR/ai/AGENTS.md" "$TARGET_HOME/.codex/AGENTS.md"
	link_path "$DOTFILES_DIR/ai/AGENTS.md" "$TARGET_HOME/.config/opencode/AGENTS.md"
	link_path "$DOTFILES_DIR/ai/REVIEW.md" "$TARGET_HOME/.claude/REVIEW.md"
}

is_skill_approved() {
	local name="$1"
	local allowlist="$2"
	local line
	[[ -f $allowlist ]] || return 1
	while IFS= read -r line || [[ -n $line ]]; do
		line="${line%%#*}"
		line="${line#"${line%%[![:space:]]*}"}"
		line="${line%"${line##*[![:space:]]}"}"
		if [[ $line == "$name" ]]; then
			return 0
		fi
	done <"$allowlist"
	return 1
}

link_skills() {
	local src_root="$1"
	local dest_root="$2"
	local allowlist="$3"
	[[ -d $src_root ]] || return 0
	local src name
	for src in "$src_root"/*/; do
		[[ -d $src ]] || continue
		name="$(basename -- "${src%/}")"
		if ! is_skill_approved "$name" "$allowlist"; then
			echo "  skip: skill '$name' is not approved in $allowlist"
			continue
		fi
		link_path "${src%/}" "$dest_root/$name"
	done
}

install_ai_skills() {
	echo "[*] Linking AI skills"
	link_skills "$DOTFILES_DIR/ai/skills" "$TARGET_HOME/.claude/skills" "$DOTFILES_DIR/ai/approved-skills.txt"
	link_skills "$DOTFILES_DIR/ai/skills" "$TARGET_HOME/.codex/skills" "$DOTFILES_DIR/ai/approved-skills.txt"
	link_skills "$DOTFILES_DIR/ai/skills" "$TARGET_HOME/.config/opencode/skills" "$DOTFILES_DIR/ai/approved-skills.txt"
	link_skills "$DOTFILES_DIR/ai/claude/skills" "$TARGET_HOME/.claude/skills" "$DOTFILES_DIR/ai/claude/approved-skills.txt"
	link_skills "$DOTFILES_DIR/ai/codex/skills" "$TARGET_HOME/.codex/skills" "$DOTFILES_DIR/ai/codex/approved-skills.txt"
	link_skills "$DOTFILES_DIR/ai/opencode/skills" "$TARGET_HOME/.config/opencode/skills" "$DOTFILES_DIR/ai/opencode/approved-skills.txt"
}

sync_json_manifest() {
	local manifest="$1"
	local target="$2"
	local key="${3:-}"
	local -a args=(json --manifest "$manifest" --target "$target")
	if [[ -n $key ]]; then
		args+=(--key "$key")
	fi
	if [[ -n $ROOT_DIR ]]; then
		args+=(--root "$TARGET_HOME")
	fi
	if $DRY_RUN; then
		args+=(--dry-run)
	fi
	python3 "$DOTFILES_DIR/scripts/ai_sync.py" "${args[@]}"
}

sync_toml_manifest() {
	local manifest="$1"
	local target="$2"
	local name="$3"
	local -a args=(tomlblock --manifest "$manifest" --target "$target" --name "$name")
	if [[ -n $ROOT_DIR ]]; then
		args+=(--root "$TARGET_HOME")
	fi
	if $DRY_RUN; then
		args+=(--dry-run)
	fi
	python3 "$DOTFILES_DIR/scripts/ai_sync.py" "${args[@]}"
}

install_ai_plugins() {
	echo "[*] Syncing AI plugins"
	if ! command -v python3 >/dev/null 2>&1; then
		echo "  warn: python3 not found; skipping plugin sync" >&2
		return 0
	fi
	sync_json_manifest "$DOTFILES_DIR/ai/claude/plugins.json" "$TARGET_HOME/.claude/settings.json"
	sync_toml_manifest "$DOTFILES_DIR/ai/codex/plugins.toml" "$TARGET_HOME/.codex/config.toml" plugins
	sync_json_manifest "$DOTFILES_DIR/ai/opencode/plugins.json" "$TARGET_HOME/.config/opencode/opencode.json"
}

install_ai_mcp() {
	echo "[*] Syncing AI MCP servers"
	if ! command -v python3 >/dev/null 2>&1; then
		echo "  warn: python3 not found; skipping MCP sync" >&2
		return 0
	fi
	sync_json_manifest "$DOTFILES_DIR/ai/claude/mcp.json" "$TARGET_HOME/.claude.json" mcpServers
	sync_toml_manifest "$DOTFILES_DIR/ai/codex/mcp.toml" "$TARGET_HOME/.codex/config.toml" mcp
	sync_json_manifest "$DOTFILES_DIR/ai/opencode/mcp.json" "$TARGET_HOME/.config/opencode/opencode.json" mcp
}

install_zsh() {
	echo "[*] Installing oh-my-zsh"
	if [[ ! -d "$TARGET_HOME/.oh-my-zsh" ]]; then
		if $DRY_RUN; then
			printf '[dry-run] git clone --depth=1 https://github.com/ohmyzsh/ohmyzsh.git %s\n' "$TARGET_HOME/.oh-my-zsh"
		else
			git clone --depth=1 https://github.com/ohmyzsh/ohmyzsh.git "$TARGET_HOME/.oh-my-zsh"
		fi
	else
		echo "  oh-my-zsh already installed"
	fi

	local zsh_bin
	zsh_bin="$(command -v zsh || true)"
	if [[ -n $ROOT_DIR ]]; then
		echo "  skip: --root mode leaves the login shell unchanged"
	elif [[ -n $zsh_bin && ${SHELL:-} != "$zsh_bin" ]]; then
		echo "  setting login shell to $zsh_bin"
		run chsh -s "$zsh_bin"
	fi
}

install_tmux() {
	echo "[*] Installing TPM"
	run mkdir -p "$TARGET_HOME/.tmux/plugins"
	if [[ ! -d "$TARGET_HOME/.tmux/plugins/tpm" ]]; then
		if $DRY_RUN; then
			printf '[dry-run] git clone --depth=1 https://github.com/tmux-plugins/tpm %s\n' "$TARGET_HOME/.tmux/plugins/tpm"
		else
			git clone --depth=1 https://github.com/tmux-plugins/tpm "$TARGET_HOME/.tmux/plugins/tpm"
		fi
	else
		echo "  tpm already installed"
	fi
}

install_nvim() {
	echo "[*] Installing Neovim (latest stable)"
	local arch
	case "$(uname -m)" in
	x86_64 | amd64) arch=x86_64 ;;
	aarch64 | arm64) arch=arm64 ;;
	*)
		echo "Unsupported architecture: $(uname -m)" >&2
		return 1
		;;
	esac

	# nosemgrep: unverified-latest-download -- installs latest stable Neovim on purpose
	local url="https://github.com/neovim/neovim/releases/latest/download/nvim-linux-${arch}.tar.gz"
	if $DRY_RUN; then
		printf '[dry-run] download %s and install into %s/.local/opt/nvim\n' "$url" "$TARGET_HOME"
		return 0
	fi

	local tmp
	tmp="$(mktemp -d)"
	curl -fL "$url" -o "$tmp/nvim.tar.gz"
	tar -xzf "$tmp/nvim.tar.gz" -C "$tmp"

	mkdir -p "$TARGET_HOME/.local/opt" "$TARGET_HOME/.local/bin"
	rm -rf "$TARGET_HOME/.local/opt/nvim"
	mv "$tmp/nvim-linux-${arch}" "$TARGET_HOME/.local/opt/nvim"
	ln -sfn "$TARGET_HOME/.local/opt/nvim/bin/nvim" "$TARGET_HOME/.local/bin/nvim"
	rm -rf "$tmp"

	echo "  installed $("$TARGET_HOME/.local/bin/nvim" --version | head -n1)"

	if [[ -n $ROOT_DIR ]]; then
		echo "  skip: --root mode skips Neovim plugin bootstrap"
	elif [[ ! -f "$TARGET_HOME/.local/share/nvim/lazy/lazy.nvim/lua/lazy/init.lua" ]]; then
		echo "  bootstrapping lazy.nvim plugins"
		"$TARGET_HOME/.local/bin/nvim" --headless "+Lazy! sync" +qa ||
			echo "  warn: Lazy sync exited non-zero; open nvim and run :Lazy"
	fi
}

if should_run packages; then install_packages; fi
if should_run links; then install_links; fi
if should_run_ai_part ai-instructions; then install_ai_instructions; fi
if should_run_ai_part ai-skills; then install_ai_skills; fi
if should_run_ai_part ai-plugins; then install_ai_plugins; fi
if should_run_ai_part ai-mcp; then install_ai_mcp; fi
if should_run zsh; then install_zsh; fi
if should_run tmux; then install_tmux; fi
if should_run nvim; then install_nvim; fi

echo "Done."
