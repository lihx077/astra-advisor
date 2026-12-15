<#
.SYNOPSIS
    Safely install or upgrade the astra-advisor global Antigravity plugin on Windows.
.DESCRIPTION
    Checks Python 3.10+ first, verifies bidirectional non-overlap with the source repository
    and ancestor symlink safety, requires verified ownership marker (.astra-advisor-managed)
    for existing directories, stages all files with full integrity checks, backs up modified
    rules/AGENTS.md, swaps with rollback protection, and runs zero-quota --doctor.
#>
[CmdletBinding()]
param(
    [string]$TargetDir = (Join-Path $env:USERPROFILE ".gemini\config\plugins\astra-advisor"),
    [switch]$SkipDoctor,
    [switch]$PreserveRules,
    [switch]$MigrateLegacy
)

$ErrorActionPreference = "Stop"

function Test-IsReparsePoint {
    param([string]$LiteralPath)
    if (-not (Test-Path -LiteralPath $LiteralPath)) { return $false }
    $item = Get-Item -LiteralPath $LiteralPath -Force
    return (($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0)
}

function Assert-NoReparseAncestors {
    param([string]$NormalizedPath)
    $cur = $NormalizedPath
    while ($cur) {
        if (Test-Path -LiteralPath $cur) {
            if (Test-IsReparsePoint -LiteralPath $cur) {
                throw "Refusing path containing a symlink or reparse point ancestor: $cur"
            }
        }
        $parent = Split-Path -Parent $cur
        if ([string]::IsNullOrEmpty($parent) -or $parent -ieq $cur) { break }
        $cur = $parent
    }
}

function Get-NormalizedFullPath {
    param([string]$PathValue)
    if ([string]::IsNullOrWhiteSpace($PathValue)) {
        throw "TargetDir must not be empty."
    }
    return [System.IO.Path]::GetFullPath($PathValue).TrimEnd('\', '/')
}

function Find-Python310Plus {
    foreach ($candidate in @("python", "python3")) {
        $cmd = Get-Command $candidate -ErrorAction SilentlyContinue
        if (-not $cmd) { continue }
        try {
            $ok = & $cmd.Source -c "import sys; print('OK' if sys.version_info >= (3, 10) else 'OLD')" 2>$null
            if ($LASTEXITCODE -eq 0 -and ($ok | Select-Object -First 1) -eq "OK") {
                return $cmd.Source
            }
        } catch {
            continue
        }
    }
    return $null
}

$RepoRoot = Get-NormalizedFullPath $PSScriptRoot
$SourcePluginDir = Join-Path $RepoRoot "plugin"
$ReleaseFiles = @(
    "plugin.json",
    "README.md",
    "rules\AGENTS.md",
    "skills\astra-advisor\SKILL.md",
    "skills\astra-advisor\scripts\ask_astra.py",
    "skills\astra-advisor\scripts\test_ask_astra.py",
    "skills\astra-advisor\scripts\schemas\review_score.schema.json",
    "skills\astra-advisor\scripts\schemas\advise_unblock.schema.json"
)
$RequiredRelFiles = @(
    "plugin.json",
    "rules\AGENTS.md",
    "skills\astra-advisor\SKILL.md",
    "skills\astra-advisor\scripts\ask_astra.py",
    "skills\astra-advisor\scripts\schemas\review_score.schema.json",
    "skills\astra-advisor\scripts\schemas\advise_unblock.schema.json"
)

foreach ($rel in $RequiredRelFiles) {
    if (-not (Test-Path -LiteralPath (Join-Path $SourcePluginDir $rel) -PathType Leaf)) {
        throw "Source plugin bundle is incomplete (missing plugin\$rel)."
    }
}

$PythonBin = Find-Python310Plus
if (-not $PythonBin) {
    throw "Python 3.10+ is required on PATH before installing astra-advisor."
}

$NormTarget = Get-NormalizedFullPath $TargetDir
$Root = [System.IO.Path]::GetPathRoot($NormTarget).TrimEnd('\', '/')
$HomeNorm = Get-NormalizedFullPath $env:USERPROFILE

if ($NormTarget -ieq $Root -or $NormTarget.Length -le 3 -or $NormTarget -ieq $HomeNorm) {
    throw "Refusing unsafe target path: $NormTarget"
}

# Bidirectional source repository overlap protection (blocks repo root, ancestors, AND descendants such as plugin/)
if ($RepoRoot -ieq $NormTarget -or
    $RepoRoot.StartsWith("$NormTarget\", [System.StringComparison]::OrdinalIgnoreCase) -or
    $NormTarget.StartsWith("$RepoRoot\", [System.StringComparison]::OrdinalIgnoreCase)) {
    throw "Refusing target path overlapping source repository: $NormTarget"
}

Assert-NoReparseAncestors -NormalizedPath $NormTarget

$ParentDir = Split-Path -Parent $NormTarget
if (-not (Test-Path -LiteralPath $ParentDir)) {
    New-Item -ItemType Directory -Path $ParentDir -Force | Out-Null
}
Assert-NoReparseAncestors -NormalizedPath $ParentDir

function Assert-ExistingOwnership {
    param([string]$DirPath)
    $item = Get-Item -LiteralPath $DirPath -Force
    if (-not $item.PSIsContainer) {
        throw "Target path exists and is a file, not a plugin directory: $DirPath"
    }
    $manifestPath = Join-Path $DirPath "plugin.json"
    $markerPath = Join-Path $DirPath ".astra-advisor-managed"
    $scriptPath = Join-Path $DirPath "skills\astra-advisor\scripts\ask_astra.py"

    if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) {
        throw "Refusing to modify non-plugin directory (missing plugin.json): $DirPath"
    }
    try {
        $manifest = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
    } catch {
        throw "Refusing to modify directory with unreadable plugin.json: $DirPath"
    }
    if ($manifest.name -ne "astra-advisor") {
        throw "Refusing to modify directory owned by another plugin ('$($manifest.name)'): $DirPath"
    }

    $hasValidMarker = $false
    if (Test-Path -LiteralPath $markerPath -PathType Leaf) {
        $markerText = (Get-Content -LiteralPath $markerPath -Raw -Encoding UTF8).Trim()
        if ($markerText -eq "managed-by=astra-advisor-installer") {
            $hasValidMarker = $true
        }
    }
    if (-not $hasValidMarker) {
        if ($MigrateLegacy -and (Test-Path -LiteralPath $scriptPath -PathType Leaf)) {
            Write-Host "[install] Migrating pre-marker legacy installation (-MigrateLegacy)..." -ForegroundColor Yellow
        } else {
            throw "Refusing to overwrite directory without valid .astra-advisor-managed marker (pass -MigrateLegacy only for pre-marker installs): $DirPath"
        }
    }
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

$nonce = [System.Guid]::NewGuid().ToString("N").Substring(0, 8)
$StageDir = Join-Path $ParentDir ".astra-advisor.staging.$nonce"
$BackupDir = Join-Path $ParentDir ".astra-advisor.backup.$nonce"

try {
    # Full target safety & ownership verification INSIDE exclusive install lock
    Assert-NoReparseAncestors -NormalizedPath $NormTarget
    $HadExisting = Test-Path -LiteralPath $NormTarget
    if ($HadExisting) {
        Assert-ExistingOwnership -DirPath $NormTarget
    }

    Write-Host "[install] Staging release plugin files..." -ForegroundColor Cyan
    New-Item -ItemType Directory -Path $StageDir -Force | Out-Null
    foreach ($rel in $ReleaseFiles) {
        $srcFile = Join-Path $SourcePluginDir $rel
        if (-not (Test-Path -LiteralPath $srcFile -PathType Leaf)) { continue }
        $dstFile = Join-Path $StageDir $rel
        $dstParent = Split-Path -Parent $dstFile
        if (-not (Test-Path -LiteralPath $dstParent)) {
            New-Item -ItemType Directory -Path $dstParent -Force | Out-Null
        }
        Copy-Item -LiteralPath $srcFile -Destination $dstFile -Force
    }
    Set-Content -LiteralPath (Join-Path $StageDir ".astra-advisor-managed") -Value "managed-by=astra-advisor-installer" -Encoding UTF8

    foreach ($rel in $RequiredRelFiles) {
        if (-not (Test-Path -LiteralPath (Join-Path $StageDir $rel) -PathType Leaf)) {
            throw "Staged plugin copy failed integrity check (missing $rel)."
        }
    }

    if ($HadExisting) {
        # Locked, sanitized, idempotent merge of legacy in-plugin usage stats before replacing target
        $legacyStats = Join-Path $NormTarget ".usage_stats.jsonl"
        if (Test-Path -LiteralPath $legacyStats -PathType Leaf) {
            $stagedScript = Join-Path $StageDir "skills\astra-advisor\scripts\ask_astra.py"
            & $PythonBin $stagedScript --migrate-stats-from $legacyStats | Out-Null
            if ($LASTEXITCODE -ne 0) {
                throw "Failed to safely migrate legacy usage stats ledger from $legacyStats; aborting upgrade to preserve history."
            }
            Write-Host "[install] Safely sanitized & merged legacy usage ledger into user state directory." -ForegroundColor Yellow
        }

        $oldRules = Join-Path $NormTarget "rules\AGENTS.md"
        $newRules = Join-Path $StageDir "rules\AGENTS.md"
        if ((Test-Path -LiteralPath $oldRules -PathType Leaf) -and (Test-Path -LiteralPath $newRules -PathType Leaf)) {
            $oldHash = (Get-FileHash -LiteralPath $oldRules -Algorithm SHA256).Hash
            $newHash = (Get-FileHash -LiteralPath $newRules -Algorithm SHA256).Hash
            if ($oldHash -ne $newHash) {
                $stamp = Get-Date -Format "yyyyMMdd_HHmmss"
                $rulesBak = Join-Path $ParentDir "astra-advisor.AGENTS.backup.$stamp.$nonce.md"
                Copy-Item -LiteralPath $oldRules -Destination $rulesBak -Force
                if ($PreserveRules) {
                    Copy-Item -LiteralPath $oldRules -Destination $newRules -Force
                    Write-Host "[install] Preserved existing customized rules/AGENTS.md (backup: $rulesBak)" -ForegroundColor Yellow
                } else {
                    Write-Host "[install] Backed up modified rules/AGENTS.md to: $rulesBak" -ForegroundColor Yellow
                }
            }
        }

        Write-Host "[install] Upgrading existing installation safely (with rollback protection)..." -ForegroundColor Cyan
        Move-Item -LiteralPath $NormTarget -Destination $BackupDir -Force
    } else {
        Write-Host "[install] Installing plugin to: $NormTarget" -ForegroundColor Cyan
    }

    Move-Item -LiteralPath $StageDir -Destination $NormTarget -Force

    if (Test-Path -LiteralPath $BackupDir) {
        Remove-Item -LiteralPath $BackupDir -Recurse -Force
    }
} catch {
    Write-Warning "[install] Installation transaction failed: $($_.Exception.Message)"
    if (Test-Path -LiteralPath $StageDir) {
        Remove-Item -LiteralPath $StageDir -Recurse -Force -ErrorAction SilentlyContinue
    }
    if ((Test-Path -LiteralPath $BackupDir) -and (-not (Test-Path -LiteralPath $NormTarget))) {
        Write-Warning "[install] Rolling back previous installation..."
        Move-Item -LiteralPath $BackupDir -Destination $NormTarget -Force
    }
    throw
} finally {
    if ($null -ne $LockStream) {
        $LockStream.Dispose()
    }
    Remove-Item -LiteralPath $LockPath -Force -ErrorAction SilentlyContinue
}

Write-Host "[install] Plugin files installed successfully at: $NormTarget" -ForegroundColor Green

if (-not $SkipDoctor) {
    $InstalledScript = Join-Path $NormTarget "skills\astra-advisor\scripts\ask_astra.py"
    Write-Host "[install] Running zero-quota environment check (--doctor)..." -ForegroundColor Cyan
    & $PythonBin $InstalledScript --doctor
    if ($LASTEXITCODE -ne 0) {
        Write-Warning "[install] Files are installed, but --doctor reported unresolved runtime prerequisites (see hints above)."
        exit 1
    }
}

Write-Host ""
Write-Host "All checks passed! Open Antigravity and verify 'astra-advisor' in Customizations -> Plugins." -ForegroundColor Green
