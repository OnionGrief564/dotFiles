#!/usr/bin/env bash
set -euo pipefail

# Installs the skillspector CLI with uv.
#
# Usage:
#   scripts/install-skillspector.sh [--apply] [--dry-run] [--python VERSION]
#
# The default mode is a read-only dry-run. Pass --apply to run the install.
# The uv command is:
#   uv tool install --python 3.13 git+https://github.com/NVIDIA/skillspector.git

PYTHON_VERSION="3.13"
DRY_RUN=true
# nosemgrep: unpinned-git-install -- tracks upstream main on purpose
PACKAGE="git+https://github.com/NVIDIA/skillspector.git"

usage() {
	cat <<'EOF'
Usage: install-skillspector.sh [options]

Options:
  --python <ver>  Python version for uv to use (default: 3.13)
  --apply         Run the install (default is a read-only dry-run preview)
  --dry-run       Print the command without running it (default)
  -h, --help      Show this help
EOF
}

while [[ $# -gt 0 ]]; do
	case "$1" in
	--python)
		if [[ $# -lt 2 || -z $2 || $2 == -* ]]; then
			echo "Missing value for --python" >&2
			exit 1
		fi
		PYTHON_VERSION="$2"
		shift 2
		;;
	--python=*)
		PYTHON_VERSION="${1#*=}"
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

if [[ -z $PYTHON_VERSION ]]; then
	echo "Missing value for --python" >&2
	exit 1
fi

cmd=(uv tool install --python "$PYTHON_VERSION" "$PACKAGE")

if $DRY_RUN; then
	printf '[dry-run] %s\n' "${cmd[*]}"
	echo "Pass --apply to run it."
	exit 0
fi

if ! command -v uv >/dev/null 2>&1; then
	echo "error: uv not found. Install uv first: https://docs.astral.sh/uv/getting-started/installation/" >&2
	exit 1
fi

"${cmd[@]}"

if command -v skillspector >/dev/null 2>&1; then
	echo "  ok: $(command -v skillspector)"
else
	echo "  warn: skillspector is installed, but it is not on PATH." >&2
	bin_dir="$(uv tool dir --bin 2>/dev/null || true)"
	if [[ -n $bin_dir ]]; then
		echo "  warn: add this folder to PATH: $bin_dir" >&2
	fi
fi

echo "Done."
