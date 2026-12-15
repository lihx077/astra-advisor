<#
.SYNOPSIS
    Safely uninstall the astra-advisor global Antigravity plugin on Windows.
.DESCRIPTION
    Refuses to delete any directory lacking verified astra-advisor ownership markers,
    or overlapping the source repository (including plugin/ subdirectories) or symlinks.
#>
[CmdletBinding()]
param(
    [string]$TargetDir = (Join-Path $env:USERPROFILE ".gemini\config\plugins\astra-advisor"),
    [switch]$AllowLegacy
)

$ErrorActionPreference = "Stop"

if ([string]::IsNullOrWhiteSpace($TargetDir)) {
    throw "TargetDir must not be empty."
}

$NormTarget = [System.IO.Path]::GetFullPath($TargetDir).TrimEnd('\', '/')
$Root = [System.IO.Path]::GetPathRoot($NormTarget).TrimEnd('\', '/')
$HomeNorm = [System.IO.Path]::GetFullPath($env:USERPROFILE).TrimEnd('\', '/')
$RepoRoot = [System.IO.Path]::GetFullPath($PSScriptRoot).TrimEnd('\', '/')

if ($NormTarget -ieq $Root -or $NormTarget.Length -le 3 -or $NormTarget -ieq $HomeNorm) {
    throw "Refusing unsafe uninstall path: $NormTarget"
}

# Bidirectional source repository overlap protection (blocks repo root, ancestors, AND descendants like plugin/)
if ($RepoRoot -ieq $NormTarget -or
    $RepoRoot.StartsWith("$NormTarget\", [System.StringComparison]::OrdinalIgnoreCase) -or
    $NormTarget.StartsWith("$RepoRoot\", [System.StringComparison]::OrdinalIgnoreCase)) {
    throw "Refusing uninstall path overlapping source repository: $NormTarget"
}

$ParentDir = Split-Path -Parent $NormTarget
if (-not (Test-Path -LiteralPath $ParentDir -PathType Container)) {
    Write-Host "[uninstall] Plugin not installed at: $NormTarget" -ForegroundColor Yellow
    exit 0
}

$LockPath = Join-Path $ParentDir ".astra-advisor.install.lock"
$LockStream = $null
$lockDeadline = [DateTime]::UtcNow.AddSeconds(15)
while ($true) {
    try {
        $LockStream = [System.IO.File]::Open($LockPath, [System.IO.FileMode]::OpenOrCreate, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::None)
        break
    } catch {
        if ([DateTime]::UtcNow -ge $lockDeadline) {
            throw "Timed out waiting for exclusive install lock: $LockPath"
        }
        Start-Sleep -Milliseconds 100
    }
}

try {
    # Perform ALL reparse-point, existence, manifest, and ownership marker checks INSIDE the lock
    $cur = $NormTarget
    while ($cur) {
        if (Test-Path -LiteralPath $cur) {
            $it = Get-Item -LiteralPath $cur -Force
            if (($it.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
                throw "Refusing uninstall path containing symlink or reparse point: $cur"
            }
        }
        $parent = Split-Path -Parent $cur
        if ([string]::IsNullOrEmpty($parent) -or $parent -ieq $cur) { break }
        $cur = $parent
    }

    if (-not (Test-Path -LiteralPath $NormTarget)) {
        Write-Host "[uninstall] Plugin not installed at: $NormTarget" -ForegroundColor Yellow
        exit 0
    }

    $item = Get-Item -LiteralPath $NormTarget -Force
    if (-not $item.PSIsContainer) {
        throw "Target path is a file, not a plugin directory: $NormTarget"
    }

    $manifestPath = Join-Path $NormTarget "plugin.json"
    $markerPath = Join-Path $NormTarget ".astra-advisor-managed"
    $scriptPath = Join-Path $NormTarget "skills\astra-advisor\scripts\ask_astra.py"

    if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) {
        throw "Refusing to remove non-plugin directory (missing plugin.json): $NormTarget"
    }
    try {
        $manifest = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
    } catch {
        throw "Refusing to remove directory with unreadable plugin.json: $NormTarget"
    }
    if ($manifest.name -ne "astra-advisor") {
        throw "Refusing to remove directory owned by another plugin ('$($manifest.name)'): $NormTarget"
    }

    $hasValidMarker = $false
    if (Test-Path -LiteralPath $markerPath -PathType Leaf) {
        $markerText = (Get-Content -LiteralPath $markerPath -Raw -Encoding UTF8).Trim()
        if ($markerText -eq "managed-by=astra-advisor-installer") {
            $hasValidMarker = $true
        }
    }
    if (-not $hasValidMarker) {
        if (-not ($AllowLegacy -and (Test-Path -LiteralPath $scriptPath -PathType Leaf))) {
            throw "Refusing to remove directory without valid .astra-advisor-managed marker (pass -AllowLegacy only for pre-marker installs): $NormTarget"
        }
    }

    Remove-Item -LiteralPath $NormTarget -Recurse -Force
    Write-Host "[uninstall] Removed verified astra-advisor plugin directory: $NormTarget" -ForegroundColor Green
} finally {
    if ($null -ne $LockStream) {
        $LockStream.Dispose()
    }
    Remove-Item -LiteralPath $LockPath -Force -ErrorAction SilentlyContinue
}
