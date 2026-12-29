#Requires -Version 5.1
<#
.SYNOPSIS
    Installs the skillspector CLI with uv.

.DESCRIPTION
    Runs: uv tool install --python 3.13 git+https://github.com/NVIDIA/skillspector.git
    Works on Windows PowerShell 5.1 and PowerShell 7+.
    Without -Apply the script only prints what it would do.

.PARAMETER Apply
    Run the install command.

.PARAMETER DryRun
    Print actions without changing anything (default mode).

.PARAMETER Python
    Python version for uv to use (default: 3.13).

.EXAMPLE
    ./scripts/install-skillspector.ps1
    ./scripts/install-skillspector.ps1 -Apply
    ./scripts/install-skillspector.ps1 -Apply -Python 3.13
#>
[CmdletBinding()]
param(
    [switch]$DryRun,
    [switch]$Apply,
    [string]$Python = '3.13'
)

$ErrorActionPreference = 'Stop'

if ($Apply -and $PSBoundParameters.ContainsKey('DryRun')) {
    throw 'Use either -Apply or -DryRun, not both.'
}
if (-not $Apply) { $DryRun = $true }

# nosemgrep: unpinned-git-install -- tracks upstream main on purpose
$Package = 'git+https://github.com/NVIDIA/skillspector.git'
$uvArgs = @('tool', 'install', '--python', $Python, $Package)

if ($DryRun) {
    Write-Host "[dry-run] uv $($uvArgs -join ' ')"
    Write-Host 'Pass -Apply to run it.'
    exit 0
}

$uv = Get-Command uv -ErrorAction SilentlyContinue
if (-not $uv) {
    Write-Error 'uv not found. Install uv first: https://docs.astral.sh/uv/getting-started/installation/'
    exit 1
}

& $uv.Source @uvArgs
if ($LASTEXITCODE -ne 0) {
    Write-Error "uv tool install failed with exit code $LASTEXITCODE"
    exit $LASTEXITCODE
}

$installed = Get-Command skillspector -ErrorAction SilentlyContinue
if ($installed) {
    $version = & $installed.Source --version 2>&1 | Select-Object -First 1
    Write-Host "  ok: $($installed.Source) ($version)"
}
else {
    $binDir = ''
    try {
        $binDir = [string](& uv tool dir --bin 2>$null | Select-Object -First 1)
    }
    catch {
        $binDir = ''
    }
    Write-Warning 'skillspector is installed, but it is not on PATH.'
    if ($binDir) {
        Write-Warning "Add this folder to PATH: $binDir"
    }
}

Write-Host 'Done.'
