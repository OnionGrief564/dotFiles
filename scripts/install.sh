#!/usr/bin/env bash
set -euo pipefail

# Symlink-based dotfiles installer for Linux / WSL.
#
# Usage:
#   scripts/install.sh [--only component1,component2] [--dry-run]
#
# Components: packages, links, zsh, tmux, nvim

DOTFILES_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
DRY_RUN=false
ONLY=""

usage() {
	cat <<'EOF'
Usage: install.sh [options]

Options:
  --only <list>   Comma-separated components to install:
                  packages,links,zsh,tmux,nvim
                  (default: all components)
  --dry-run       Print actions without executing them
  -h, --help      Show this help
EOF
}

while [[ $# -gt 0 ]]; do
	case "$1" in
	--only)
		ONLY="${2:-}"
		shift 2
		;;
	--only=*)
		ONLY="${1#*=}"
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

should_run() {
	[[ -z "$ONLY" ]] && return 0
	[[ ",$ONLY," == *",$1,"* ]]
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

	if [[ -L "$dest" && "$(readlink "$dest")" == "$src" ]]; then
		echo "  ok: $dest -> $src"
		return 0
	fi

	if [[ -e "$dest" || -L "$dest" ]]; then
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
	run sudo apt-get update -y
	run sudo apt-get install -y \
		curl git zsh tmux unzip build-essential \
		ripgrep fd-find fzf
}

install_links() {
	echo "[*] Linking dotfiles from $DOTFILES_DIR"
	link_path "$DOTFILES_DIR" "$HOME/.dotfiles"
	link_path "$DOTFILES_DIR/bashrc" "$HOME/.bashrc"
	link_path "$DOTFILES_DIR/zshrc" "$HOME/.zshrc"
	link_path "$DOTFILES_DIR/.gitconfig" "$HOME/.gitconfig"
	link_path "$DOTFILES_DIR/tmux.conf" "$HOME/.tmux.conf"
	link_path "$DOTFILES_DIR/config.fish" "$HOME/.config/fish/config.fish"
	link_path "$DOTFILES_DIR/jj-config.toml" "$HOME/.config/jj/config.toml"
	link_path "$DOTFILES_DIR/nvim" "$HOME/.config/nvim"
}

install_zsh() {
	echo "[*] Installing oh-my-zsh"
	if [[ ! -d "$HOME/.oh-my-zsh" ]]; then
		if $DRY_RUN; then
			printf '[dry-run] git clone --depth=1 https://github.com/ohmyzsh/ohmyzsh.git %s\n' "$HOME/.oh-my-zsh"
		else
			git clone --depth=1 https://github.com/ohmyzsh/ohmyzsh.git "$HOME/.oh-my-zsh"
		fi
	else
		echo "  oh-my-zsh already installed"
	fi

	local zsh_bin
	zsh_bin="$(command -v zsh || true)"
	if [[ -n "$zsh_bin" && "${SHELL:-}" != "$zsh_bin" ]]; then
		echo "  setting login shell to $zsh_bin"
		run chsh -s "$zsh_bin"
	fi
}

install_tmux() {
	echo "[*] Installing TPM"
	run mkdir -p "$HOME/.tmux/plugins"
	if [[ ! -d "$HOME/.tmux/plugins/tpm" ]]; then
		if $DRY_RUN; then
			printf '[dry-run] git clone --depth=1 https://github.com/tmux-plugins/tpm %s\n' "$HOME/.tmux/plugins/tpm"
		else
			git clone --depth=1 https://github.com/tmux-plugins/tpm "$HOME/.tmux/plugins/tpm"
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

	local url="https://github.com/neovim/neovim/releases/latest/download/nvim-linux-${arch}.tar.gz"
	if $DRY_RUN; then
		printf '[dry-run] download %s and install into %s/.local/opt/nvim\n' "$url" "$HOME"
		return 0
	fi

	local tmp
	tmp="$(mktemp -d)"
	curl -fL "$url" -o "$tmp/nvim.tar.gz"
	tar -xzf "$tmp/nvim.tar.gz" -C "$tmp"

	mkdir -p "$HOME/.local/opt" "$HOME/.local/bin"
	rm -rf "$HOME/.local/opt/nvim"
	mv "$tmp/nvim-linux-${arch}" "$HOME/.local/opt/nvim"
	ln -sfn "$HOME/.local/opt/nvim/bin/nvim" "$HOME/.local/bin/nvim"
	rm -rf "$tmp"

	echo "  installed $("$HOME/.local/bin/nvim" --version | head -n1)"

	if [[ ! -f "$HOME/.local/share/nvim/lazy/lazy.nvim/lua/lazy/init.lua" ]]; then
		echo "  bootstrapping lazy.nvim plugins"
		"$HOME/.local/bin/nvim" --headless "+Lazy! sync" +qa ||
			echo "  warn: Lazy sync exited non-zero; open nvim and run :Lazy"
	fi
}

if should_run packages; then install_packages; fi
if should_run links; then install_links; fi
if should_run zsh; then install_zsh; fi
if should_run tmux; then install_tmux; fi
if should_run nvim; then install_nvim; fi

echo "Done."
