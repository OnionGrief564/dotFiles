#Requires -Version 5.1
<#
.SYNOPSIS
    Symlink-based dotfiles installer for Windows.

.DESCRIPTION
    Links Windows configs from this repository into their expected locations.
    Run from any directory; the repository root is derived from this script.

.PARAMETER Only
    Optional component list: profile, nvim, jj, ai, ai-instructions,
    ai-skills, ai-plugins, ai-mcp, apps (default: profile, nvim, jj, ai).

.PARAMETER Apply
    Apply changes. Without this switch the script runs in read-only dry-run mode.

.PARAMETER DryRun
    Print actions without changing anything (default mode, kept for compatibility).

.PARAMETER Root
    Target directory instead of $HOME. Use this for isolated tests.

.PARAMETER IncludeApps
    Also link VSCode and Windows Terminal settings (only if installed).

.EXAMPLE
    ./scripts/install.ps1 -Only profile,nvim
    ./scripts/install.ps1 -Only ai -Apply
    ./scripts/install.ps1 -Only ai -Root C:\Temp\test-home -Apply
#>
[CmdletBinding()]
param(
    [string[]]$Only = @(),
    [switch]$DryRun,
    [switch]$Apply,
    [string]$Root = '',
    [switch]$IncludeApps
)

$ErrorActionPreference = 'Stop'

$Only = @(
    $Only |
        ForEach-Object { $_ -split ',' } |
        ForEach-Object { $_.Trim() } |
        Where-Object { $_ }
)

if ($Apply -and $PSBoundParameters.ContainsKey('DryRun')) {
    throw 'Use either -Apply or -DryRun, not both.'
}
if (-not $Apply) { $DryRun = $true }

$DotfilesDir = Split-Path -Parent $PSScriptRoot
$script:SafeRoot = if ($Root) { $Root } else { '' }
$TargetHome = if ($Root) { $Root } else { $HOME }
$TargetLocalAppData = if ($Root) { Join-Path $TargetHome 'AppData\Local' } else { $env:LOCALAPPDATA }
$TargetAppData = if ($Root) { Join-Path $TargetHome 'AppData\Roaming' } else { $env:APPDATA }
if ($Root) {
    $profileRelative = $null
    $homePrefix = $HOME.TrimEnd('\') + '\'
    if ($PROFILE.StartsWith($homePrefix, [System.StringComparison]::OrdinalIgnoreCase)) {
        $profileRelative = $PROFILE.Substring($homePrefix.Length)
    }
    if ($profileRelative) {
        $TargetProfile = Join-Path $TargetHome $profileRelative
    }
    else {
        $TargetProfile = Join-Path $TargetHome 'Documents\WindowsPowerShell\Microsoft.PowerShell_profile.ps1'
    }
}
else {
    $TargetProfile = $PROFILE
}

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

function Test-AiPart {
    param([Parameter(Mandatory)][string]$Name)
    if ($Only.Count -eq 0) { return $true }
    return (($Only -contains 'ai') -or ($Only -contains $Name))
}

function Assert-SafeTargetPath {
    param([Parameter(Mandatory)][string]$Path)
    $full = [System.IO.Path]::GetFullPath($Path)

    if ($script:SafeRoot) {
        $rootFull = [System.IO.Path]::GetFullPath($script:SafeRoot).TrimEnd([char[]]@('\', '/'))
        $prefix = $rootFull + '\'
        if (-not $full.StartsWith($prefix, [System.StringComparison]::OrdinalIgnoreCase)) {
            throw "Refusing to write outside root $($script:SafeRoot): $Path"
        }
        $pathRoot = [System.IO.Path]::GetPathRoot($full)
        $current = $pathRoot
        $relative = $full.Substring($pathRoot.Length)
        foreach ($part in ($relative -split '[\\/]' | Where-Object { $_ })) {
            $current = Join-Path $current $part
            $item = Get-Item -LiteralPath $current -Force -ErrorAction SilentlyContinue
            if ($item -and (($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0)) {
                throw "Refusing to write through symlink or reparse point: $current"
            }
        }
    }
    else {
        $item = Get-Item -LiteralPath $full -Force -ErrorAction SilentlyContinue
        if ($item -and (($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0)) {
            throw "Refusing to write through symlink or reparse point: $full"
        }
    }
    return $full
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

    $parent = Split-Path -Parent $Destination
    if ($script:SafeRoot -and $parent) {
        Assert-SafeTargetPath -Path $parent | Out-Null
    }

    $item = Get-Item -LiteralPath $Destination -Force -ErrorAction SilentlyContinue
    if ($item -and $item.LinkType -eq 'SymbolicLink' -and $item.Target -eq $Source) {
        Write-Host "  ok: $Destination -> $Source"
        return
    }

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
    Set-DotfileLink -Source (Join-Path $DotfilesDir 'windows\profile.ps1') -Destination $TargetProfile
}

if (Test-Component 'nvim') {
    Write-Host '[*] Linking Neovim config'
    Set-DotfileLink -Source (Join-Path $DotfilesDir 'nvim') -Destination (Join-Path $TargetLocalAppData 'nvim')
}

if (Test-Component 'jj') {
    Write-Host '[*] Linking jj config'
    Set-DotfileLink -Source (Join-Path $DotfilesDir 'jj-config.toml') -Destination (Join-Path $TargetAppData 'jj\config.toml')
}

function Test-SkillApproved {
    param(
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][string]$AllowList
    )
    if (-not (Test-Path -LiteralPath $AllowList)) { return $false }
    foreach ($line in Get-Content -LiteralPath $AllowList) {
        $trimmed = ($line -replace '#.*$', '').Trim()
        if ($trimmed -eq $Name) { return $true }
    }
    return $false
}

function Set-SkillTree {
    param(
        [Parameter(Mandatory)][string]$SourceRoot,
        [Parameter(Mandatory)][string]$DestRoot,
        [Parameter(Mandatory)][string]$AllowList
    )
    if (-not (Test-Path -LiteralPath $SourceRoot)) { return }
    $dirs = @(Get-ChildItem -LiteralPath $SourceRoot -Directory)
    foreach ($dir in $dirs) {
        if (-not (Test-SkillApproved -Name $dir.Name -AllowList $AllowList)) {
            Write-Host "  skip: skill '$($dir.Name)' is not approved in $AllowList"
            continue
        }
        Set-DotfileLink -Source $dir.FullName -Destination (Join-Path $DestRoot $dir.Name)
    }
}

function ConvertTo-Hashtable {
    param($Value)
    if ($null -eq $Value) { return $null }
    if ($Value -is [System.Collections.IDictionary]) {
        $result = [ordered]@{}
        foreach ($key in $Value.Keys) { $result[$key] = ConvertTo-Hashtable $Value[$key] }
        return $result
    }
    if ($Value -is [pscustomobject]) {
        $result = [ordered]@{}
        foreach ($prop in $Value.PSObject.Properties) { $result[$prop.Name] = ConvertTo-Hashtable $prop.Value }
        return $result
    }
    if ($Value -is [System.Collections.IEnumerable] -and $Value -isnot [string]) {
        $list = @()
        foreach ($item in $Value) { $list += ConvertTo-Hashtable $item }
        return , $list
    }
    return $Value
}

function Read-JsonObject {
    param([Parameter(Mandatory)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return [ordered]@{} }
    $raw = [IO.File]::ReadAllText($Path)
    if ([string]::IsNullOrWhiteSpace($raw)) { return [ordered]@{} }
    $parsed = $raw | ConvertFrom-Json
    $converted = ConvertTo-Hashtable $parsed
    if ($null -eq $converted) { return [ordered]@{} }
    return $converted
}

function Merge-JsonValue {
    param($Base, $Overlay)
    if ($Base -is [System.Collections.IDictionary] -and $Overlay -is [System.Collections.IDictionary]) {
        $result = [ordered]@{}
        foreach ($key in $Base.Keys) { $result[$key] = $Base[$key] }
        foreach ($key in $Overlay.Keys) {
            if ($result.Contains($key)) {
                $result[$key] = Merge-JsonValue $result[$key] $Overlay[$key]
            }
            else {
                $result[$key] = $Overlay[$key]
            }
        }
        return $result
    }
    if ($Base -is [System.Collections.IEnumerable] -and $Base -isnot [string] -and $Overlay -is [System.Collections.IEnumerable] -and $Overlay -isnot [string]) {
        $result = @()
        $seen = @{}
        foreach ($item in @($Base)) {
            $marker = ($item | ConvertTo-Json -Compress -Depth 20)
            if (-not $seen.ContainsKey($marker)) {
                $result += $item
                $seen[$marker] = $true
            }
        }
        foreach ($item in @($Overlay)) {
            $marker = ($item | ConvertTo-Json -Compress -Depth 20)
            if (-not $seen.ContainsKey($marker)) {
                $result += $item
                $seen[$marker] = $true
            }
        }
        return , $result
    }
    return $Overlay
}

function Get-UniqueBackupPath {
    param([Parameter(Mandatory)][string]$Path)
    $stamp = Get-Date -Format 'yyyyMMddHHmmss'
    $candidate = "$Path.bak.$stamp"
    $index = 1
    while (Test-Path -LiteralPath $candidate) {
        $candidate = "$Path.bak.$stamp.$index"
        $index++
    }
    return $candidate
}

function Update-JsonManifest {
    param(
        [Parameter(Mandatory)][string]$Manifest,
        [Parameter(Mandatory)][string]$Target,
        [string]$Key = ''
    )
    if (-not (Test-Path -LiteralPath $Manifest)) {
        Write-Warning "Manifest not found: $Manifest"
        return
    }
    $manifestObj = Read-JsonObject $Manifest
    if ($manifestObj.Count -eq 0) {
        Write-Host "  skip: $Manifest has no entries"
        return
    }
    $Target = Assert-SafeTargetPath -Path $Target
    $targetExists = Test-Path -LiteralPath $Target
    $targetObj = [ordered]@{}
    if ($targetExists) { $targetObj = Read-JsonObject $Target }
    $overlay = $manifestObj
    if ($Key) {
        $overlay = [ordered]@{}
        $overlay[$Key] = $manifestObj
    }
    $merged = Merge-JsonValue $targetObj $overlay
    $newJson = $merged | ConvertTo-Json -Depth 50
    if ($targetExists) {
        $oldJson = $targetObj | ConvertTo-Json -Depth 50
        if ($oldJson -eq $newJson) {
            Write-Host "  ok: $Target"
            return
        }
    }
    if ($DryRun) {
        Write-Host "[dry-run] merge: $Manifest -> $Target"
        return
    }
    $parent = Split-Path -Parent $Target
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    if ($targetExists) {
        Copy-Item -LiteralPath $Target -Destination (Get-UniqueBackupPath $Target) -Force
    }
    [IO.File]::WriteAllText($Target, $newJson + "`n", (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "  merge: $Manifest -> $Target"
}

function Update-TomlManifest {
    param(
        [Parameter(Mandatory)][string]$Manifest,
        [Parameter(Mandatory)][string]$Target,
        [Parameter(Mandatory)][string]$Name
    )
    if (-not (Test-Path -LiteralPath $Manifest)) {
        Write-Warning "Manifest not found: $Manifest"
        return
    }
    $content = [IO.File]::ReadAllText($Manifest)
    $active = @(($content -split "`r?`n") | Where-Object { $_.Trim() -ne '' -and -not $_.TrimStart().StartsWith('#') })
    if ($active.Count -eq 0) {
        Write-Host "  skip: $Manifest has no active entries"
        return
    }
    $Target = Assert-SafeTargetPath -Path $Target
    $start = "# >>> dotfiles ai:$Name >>>"
    $end = "# <<< dotfiles ai:$Name <<<"
    $existing = ''
    if (Test-Path -LiteralPath $Target) { $existing = [IO.File]::ReadAllText($Target) }
    $eol = "`n"
    if ($existing.Contains("`r`n")) { $eol = "`r`n" }
    $body = $content.Trim("`r`n".ToCharArray()) -split "`r?`n"
    $block = (@($start) + @($body) + @($end)) -join $eol
    $startCount = ([regex]::Matches($existing, [regex]::Escape($start))).Count
    $endCount = ([regex]::Matches($existing, [regex]::Escape($end))).Count
    if ($startCount -eq 0 -and $endCount -eq 0) {
        if ($existing.Length -gt 0) {
            if ($existing.EndsWith("`n")) { $newText = $existing + $eol + $block + $eol }
            else { $newText = $existing + $eol + $eol + $block + $eol }
        }
        else {
            $newText = $block + $eol
        }
    }
    elseif ($startCount -eq 1 -and $endCount -eq 1) {
        $startIndex = $existing.IndexOf($start)
        $endIndex = $existing.IndexOf($end)
        if ($endIndex -le $startIndex) {
            throw "Malformed managed block markers in $Target"
        }
        $newText = $existing.Substring(0, $startIndex) + $block + $existing.Substring($endIndex + $end.Length)
    }
    else {
        throw "Malformed or duplicate managed block markers in $Target"
    }
    if ((Test-Path -LiteralPath $Target) -and $newText -eq $existing) {
        Write-Host "  ok: $Target"
        return
    }
    if ($DryRun) {
        Write-Host "[dry-run] update managed block '$Name' in $Target"
        return
    }
    $parent = Split-Path -Parent $Target
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    if (Test-Path -LiteralPath $Target) {
        Copy-Item -LiteralPath $Target -Destination (Get-UniqueBackupPath $Target) -Force
    }
    [IO.File]::WriteAllText($Target, $newText, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "  merge: $Manifest -> $Target"
}

if (Test-AiPart 'ai-instructions') {
    Write-Host '[*] Linking AI harness instructions'
    $agents = Join-Path $DotfilesDir 'ai\AGENTS.md'
    Set-DotfileLink -Source $agents -Destination (Join-Path $TargetHome '.claude\CLAUDE.md')
    Set-DotfileLink -Source $agents -Destination (Join-Path $TargetHome '.codex\AGENTS.md')
    Set-DotfileLink -Source $agents -Destination (Join-Path $TargetHome '.config\opencode\AGENTS.md')
}

if (Test-AiPart 'ai-skills') {
    Write-Host '[*] Linking AI skills'
    $sharedSkills = Join-Path $DotfilesDir 'ai\skills'
    $sharedAllowList = Join-Path $DotfilesDir 'ai\approved-skills.txt'
    Set-SkillTree -SourceRoot $sharedSkills -DestRoot (Join-Path $TargetHome '.claude\skills') -AllowList $sharedAllowList
    Set-SkillTree -SourceRoot $sharedSkills -DestRoot (Join-Path $TargetHome '.codex\skills') -AllowList $sharedAllowList
    Set-SkillTree -SourceRoot $sharedSkills -DestRoot (Join-Path $TargetHome '.config\opencode\skills') -AllowList $sharedAllowList
    Set-SkillTree -SourceRoot (Join-Path $DotfilesDir 'ai\claude\skills') -DestRoot (Join-Path $TargetHome '.claude\skills') -AllowList (Join-Path $DotfilesDir 'ai\claude\approved-skills.txt')
    Set-SkillTree -SourceRoot (Join-Path $DotfilesDir 'ai\codex\skills') -DestRoot (Join-Path $TargetHome '.codex\skills') -AllowList (Join-Path $DotfilesDir 'ai\codex\approved-skills.txt')
    Set-SkillTree -SourceRoot (Join-Path $DotfilesDir 'ai\opencode\skills') -DestRoot (Join-Path $TargetHome '.config\opencode\skills') -AllowList (Join-Path $DotfilesDir 'ai\opencode\approved-skills.txt')
}

if (Test-AiPart 'ai-plugins') {
    Write-Host '[*] Syncing AI plugins'
    Update-JsonManifest -Manifest (Join-Path $DotfilesDir 'ai\claude\plugins.json') -Target (Join-Path $TargetHome '.claude\settings.json')
    Update-TomlManifest -Manifest (Join-Path $DotfilesDir 'ai\codex\plugins.toml') -Target (Join-Path $TargetHome '.codex\config.toml') -Name 'plugins'
    Update-JsonManifest -Manifest (Join-Path $DotfilesDir 'ai\opencode\plugins.json') -Target (Join-Path $TargetHome '.config\opencode\opencode.json')
}

if (Test-AiPart 'ai-mcp') {
    Write-Host '[*] Syncing AI MCP servers'
    Update-JsonManifest -Manifest (Join-Path $DotfilesDir 'ai\claude\mcp.json') -Target (Join-Path $TargetHome '.claude.json') -Key 'mcpServers'
    Update-TomlManifest -Manifest (Join-Path $DotfilesDir 'ai\codex\mcp.toml') -Target (Join-Path $TargetHome '.codex\config.toml') -Name 'mcp'
    Update-JsonManifest -Manifest (Join-Path $DotfilesDir 'ai\opencode\mcp.json') -Target (Join-Path $TargetHome '.config\opencode\opencode.json') -Key 'mcp'
}

if (Test-Component 'apps') {
    Write-Host '[*] Linking app settings'

    $vscodeSettings = Join-Path $TargetAppData 'Code\User\settings.json'
    if (Test-Path -LiteralPath (Split-Path -Parent $vscodeSettings)) {
        Set-DotfileLink -Source (Join-Path $DotfilesDir 'vscode.json') -Destination $vscodeSettings
    }
    else {
        Write-Warning "VSCode settings folder not found; skipping $vscodeSettings"
    }

    $terminalCandidates = @(
        (Join-Path $TargetLocalAppData 'Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json'),
        (Join-Path $TargetLocalAppData 'Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json')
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
