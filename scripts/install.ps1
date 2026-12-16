#Requires -Version 5.1
<#
.SYNOPSIS
    Symlink-based dotfiles installer for Windows.

.DESCRIPTION
    Links Windows configs from this repository into their expected locations.
    Run from any directory; the repository root is derived from this script.

.PARAMETER Only
    Optional component list: profile, nvim, jj, apps (default: profile, nvim, jj).

.PARAMETER DryRun
    Print actions without changing anything.

.PARAMETER IncludeApps
    Also link VSCode and Windows Terminal settings (only if installed).

.EXAMPLE
    ./scripts/install.ps1 -DryRun
    ./scripts/install.ps1 -Only profile,nvim
#>
[CmdletBinding()]
param(
    [string[]]$Only = @(),
    [switch]$DryRun,
    [switch]$IncludeApps
)

$ErrorActionPreference = 'Stop'

$DotfilesDir = Split-Path -Parent $PSScriptRoot

function Test-Component {
    param([Parameter(Mandatory)][string]$Name)
    if ($Only.Count -eq 0) {
        if ($Name -eq 'apps') { return [bool]$IncludeApps }
        return $true
    }
    if ($Only -contains $Name) { return $true }
    if ($Name -eq 'apps' -and $Only -contains 'apps') { return [bool]$IncludeApps }
    return $false
}

function Set-DotfileLink {
    param(
        [Parameter(Mandatory)][string]$Source,
        [Parameter(Mandatory)][string]$Destination
    )

    if (-not (Test-Path -LiteralPath $Source)) {
        Write-Warning "Source not found: $Source"
        return
    }

    $item = Get-Item -LiteralPath $Destination -Force -ErrorAction SilentlyContinue
    if ($item -and $item.LinkType -eq 'SymbolicLink' -and $item.Target -eq $Source) {
        Write-Host "  ok: $Destination -> $Source"
        return
    }

    $parent = Split-Path -Parent $Destination
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        if ($DryRun) {
            Write-Host "[dry-run] mkdir $parent"
        }
        else {
            New-Item -ItemType Directory -Path $parent -Force | Out-Null
        }
    }

    if ($item) {
        $backup = "$Destination.bak.$(Get-Date -Format 'yyyyMMddHHmmss')"
        if ($DryRun) {
            Write-Host "[dry-run] mv $Destination -> $backup"
        }
        else {
            Move-Item -LiteralPath $Destination -Destination $backup -Force
        }
    }

    if ($DryRun) {
        Write-Host "[dry-run] New-Item -ItemType SymbolicLink -Path $Destination -Target $Source"
        return
    }

    try {
        New-Item -ItemType SymbolicLink -Path $Destination -Target $Source -Force | Out-Null
        Write-Host "  link: $Destination -> $Source"
    }
    catch {
        Write-Warning "Could not create symlink at ${Destination}: $($_.Exception.Message)"
        Write-Warning 'Enable Developer Mode or run as Administrator. Falling back to copy.'
        Copy-Item -Path $Source -Destination $Destination -Recurse -Force
    }
}

if (Test-Component 'profile') {
    Write-Host '[*] Linking PowerShell profile'
    Set-DotfileLink -Source (Join-Path $DotfilesDir 'windows\profile.ps1') -Destination $PROFILE
}

if (Test-Component 'nvim') {
    Write-Host '[*] Linking Neovim config'
    Set-DotfileLink -Source (Join-Path $DotfilesDir 'nvim') -Destination (Join-Path $env:LOCALAPPDATA 'nvim')
}

if (Test-Component 'jj') {
    Write-Host '[*] Linking jj config'
    Set-DotfileLink -Source (Join-Path $DotfilesDir 'jj-config.toml') -Destination (Join-Path $env:APPDATA 'jj\config.toml')
}

if (Test-Component 'apps') {
    Write-Host '[*] Linking app settings'

    $vscodeSettings = Join-Path $env:APPDATA 'Code\User\settings.json'
    if (Test-Path -LiteralPath (Split-Path -Parent $vscodeSettings)) {
        Set-DotfileLink -Source (Join-Path $DotfilesDir 'vscode.json') -Destination $vscodeSettings
    }
    else {
        Write-Warning "VSCode settings folder not found; skipping $vscodeSettings"
    }

    $terminalCandidates = @(
        (Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json'),
        (Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json')
    )
    $terminalSettings = $terminalCandidates | Where-Object { Test-Path -LiteralPath (Split-Path -Parent $_) } | Select-Object -First 1
    if ($terminalSettings) {
        Set-DotfileLink -Source (Join-Path $DotfilesDir 'windows\windows_terminal_settings.json') -Destination $terminalSettings
    }
    else {
        Write-Warning 'Windows Terminal settings folder not found; skipping'
    }
}

Write-Host 'Done.'
