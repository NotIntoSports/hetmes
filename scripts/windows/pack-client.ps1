<#
.SYNOPSIS
    Pack Hermes Windows client zip for distribution (no .git / venv / install marker).
#>
[CmdletBinding()]
param(
    [string]$OutputPath = ''
)

$ErrorActionPreference = 'Stop'
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path

if (-not $OutputPath) {
    $stamp = Get-Date -Format 'yyyyMMdd-HHmm'
    $OutputPath = Join-Path $RepoRoot "Hermes-client-$stamp.zip"
}

$ExcludeDirNames = @(
    '.git', 'venv', '.venv', 'node_modules', '__pycache__', '.pytest_cache',
    '.install', '.cursor', '.idea', '.vscode', 'dist', 'build', '.mypy_cache',
    '.ruff_cache', '.tox', 'htmlcov', '.coverage'
)

function Test-ExcludedPath([string]$Path) {
    $parts = $Path -split '[\\/]'
    foreach ($part in $parts) {
        if ($ExcludeDirNames -contains $part) { return $true }
    }
    return $false
}

function Copy-HermesTree {
    param([string]$Source, [string]$Dest)
    New-Item -ItemType Directory -Force -Path $Dest | Out-Null
    Get-ChildItem -LiteralPath $Source -Force | ForEach-Object {
        if ($_.Name -in @('.', '..')) { return }
        if ($ExcludeDirNames -contains $_.Name) { return }
        $target = Join-Path $Dest $_.Name
        if ($_.PSIsContainer) {
            Copy-HermesTree -Source $_.FullName -Dest $target
        } else {
            if ($_.Extension -eq '.pyc') { return }
            if ($_.Extension -eq '.zip') { return }
            Copy-Item -LiteralPath $_.FullName -Destination $target -Force
        }
    }
}

$stage = Join-Path ([System.IO.Path]::GetTempPath()) ("hermes-pack-" + [guid]::NewGuid().ToString('n'))
Write-Host "[hermes] Staging -> $stage" -ForegroundColor Cyan
try {
    Copy-HermesTree -Source $RepoRoot -Dest $stage

    $mustHave = @(
        'Hermes.bat',
        'Hermes.vbs',
        'README-启动.md',
        'hermes-agent\run_agent.py',
        'hermes-webui\server.py',
        'scripts\windows\launch.ps1',
        'scripts\windows\hermes-common.ps1'
    )
    $mustNotHave = @(
        'scripts\wsl\setup-and-start.sh',
        'scripts\windows\install.ps1',
        'scripts\windows\port-forward.bat',
        '安装 Hermes.bat',
        '启动 Hermes.bat'
    )
    foreach ($rel in $mustHave) {
        if (-not (Test-Path (Join-Path $stage $rel))) {
            throw "Pack validation failed, missing: $rel"
        }
    }
    foreach ($rel in $mustNotHave) {
        if (Test-Path (Join-Path $stage $rel)) {
            throw "Pack validation failed, obsolete file included: $rel"
        }
    }
    if (Test-Path (Join-Path $stage 'hermes-agent\.git')) {
        throw 'Pack validation failed: hermes-agent\.git must not be included'
    }

    if (Test-Path $OutputPath) { Remove-Item -LiteralPath $OutputPath -Force }
    Push-Location -LiteralPath $stage
    try {
        & tar.exe -a -c -f $OutputPath *
        if ($LASTEXITCODE -ne 0) { throw "tar failed (exit $LASTEXITCODE)" }
    } finally {
        Pop-Location
    }

    $mb = [math]::Round((Get-Item -LiteralPath $OutputPath).Length / 1MB, 2)
    Write-Host "[hermes] Created: $OutputPath ($mb MB)" -ForegroundColor Green
    Write-Host '[hermes] Recipient: double-click Hermes.bat' -ForegroundColor Cyan
} finally {
    if (Test-Path $stage) {
        Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue
    }
}
