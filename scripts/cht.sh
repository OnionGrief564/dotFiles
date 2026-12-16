#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_DIR="${DOTFILES_DIR:-$(cd -- "$SCRIPT_DIR/.." && pwd)}"

selected="$(cat "$DOTFILES_DIR/scripts/tmux-cht-languages" "$DOTFILES_DIR/scripts/tmux-cht-command" | fzf)" || exit 0
[[ -n "$selected" ]] || exit 0

read -r -p "Enter Query: " query

if command -v jq >/dev/null 2>&1; then
	encoded="$(printf '%s' "$query" | jq -sRr @uri)"
else
	encoded="$(printf '%s' "$query" | sed "s/ /+/g; s/'/%27/g; s/\"/%22/g")"
fi

url="https://cht.sh/${selected}/${encoded}"
# shellcheck disable=SC2016 # expanded by the inner bash, not here
tmux neww bash -c 'curl -fsS "$1"; echo; read -r -n 1 -p "Press any key to close..."' _ "$url"
