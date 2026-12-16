#!/usr/bin/env bash
set -uo pipefail

# Runs available linters/formatters in check mode. Missing tools are skipped.

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
status=0

check_tool() {
	local tool="$1"
	shift
	if command -v "$tool" >/dev/null 2>&1; then
		echo "[*] $tool"
		"$@" || status=1
	else
		echo "[skip] $tool not installed"
	fi
}

check_tool shellcheck shellcheck "$ROOT"/scripts/install.sh "$ROOT"/scripts/install-skillspector.sh "$ROOT"/scripts/cht.sh "$ROOT"/scripts/lint.sh
check_tool shfmt shfmt -d "$ROOT"/scripts/install.sh "$ROOT"/scripts/install-skillspector.sh "$ROOT"/scripts/cht.sh "$ROOT"/scripts/lint.sh
check_tool stylua stylua --check "$ROOT"/nvim

if command -v luacheck >/dev/null 2>&1; then
	echo "[*] luacheck"
	luacheck "$ROOT"/nvim/lua "$ROOT"/nvim/init.lua --globals vim --no-max-line-length || status=1
else
	echo "[skip] luacheck not installed"
fi

if command -v pwsh >/dev/null 2>&1; then
	echo "[*] PSScriptAnalyzer"
	# shellcheck disable=SC2016 # PowerShell variables, expanded inside pwsh
	pwsh -NoProfile -Command '
		$ErrorActionPreference = "Stop"
		if (Get-Module -ListAvailable -Name PSScriptAnalyzer) {
			$issues = Invoke-ScriptAnalyzer -Path "$ARGS[0]" -Severity Error,Warning
			$issues | Format-Table -AutoSize | Out-String | Write-Output
			if ($issues) { exit 1 }
		} else {
			Write-Output "[skip] PSScriptAnalyzer not installed"
		}
	' "$ROOT"/scripts/install.ps1 "$ROOT"/scripts/install-skillspector.ps1 "$ROOT"/windows/profile.ps1 || status=1
else
	echo "[skip] pwsh not installed"
fi

exit "$status"
