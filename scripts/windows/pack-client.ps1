<#
.SYNOPSIS
    Pack Hermes Windows client zip for distribution.
.PARAMETER IncludeRuntime
    Include bundle/runtime (Python 3.11.15) and pre-built venvs — recipients skip Python download.
#>
[CmdletBinding()]
param(
    [string]$OutputPath = '',
    [switch]$IncludeRuntime
)

$ErrorActionPreference = 'Stop'
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
. (Join-Path $PSScriptRoot 'hermes-common.ps1')

if (-not $OutputPath) {
    $suffix = if ($IncludeRuntime) { 'full' } else { 'lite' }
    $stamp = Get-Date -Format 'yyyyMMdd-HHmm'
    $OutputPath = Join-Path $RepoRoot "Hermes-client-$suffix-$stamp.zip"
}

if ($IncludeRuntime) {
    if (-not (Test-HermesBundledRuntimeReady)) {
        throw '缺少 bundle\runtime 内置 Python。请先运行: powershell -File scripts\windows\prepare-bundle-runtime.ps1'
    }
    Initialize-HermesBundledRuntime | Out-Null
    if (-not (Test-HermesAgentRuntimeReady)) {
        throw 'hermes-agent\venv 未就绪。请先运行 prepare-bundle-runtime.ps1'
    }
}

if ($IncludeRuntime) {
    Write-Host '[hermes] Mode: full (Python 3.11.15 + venvs included)' -ForegroundColor Cyan
} else {
    Write-Host '[hermes] Mode: lite (recipient downloads Python on first run)' -ForegroundColor Yellow
}

$exclude = @(
    '.git',
    'hermes-agent/.git',
    'hermes-webui/.git',
    '.install',
    '.cursor',
    '.idea',
    '.vscode',
    '__pycache__',
    '.pytest_cache',
    '.mypy_cache',
    '.ruff_cache',
    'node_modules',
    '*.zip',
    '*.pyc'
)
if (-not $IncludeRuntime) {
    $exclude += @('hermes-agent/venv', 'hermes-webui/.venv', 'bundle/runtime')
}

if (Test-Path $OutputPath) { Remove-Item -LiteralPath $OutputPath -Force }

Push-Location -LiteralPath $RepoRoot
try {
    $tarArgs = @('-a', '-c', '-f', $OutputPath)
    foreach ($pattern in $exclude) {
        $tarArgs += "--exclude=$pattern"
    }
    $tarArgs += '.'
    Write-Host "[hermes] Creating: $OutputPath" -ForegroundColor Cyan
    & tar.exe @tarArgs
    if ($LASTEXITCODE -ne 0) { throw "tar failed (exit $LASTEXITCODE)" }
} finally {
    Pop-Location
}

$mustHave = @(
    'Hermes.bat',
    'Hermes.vbs',
    'README-启动.md',
    'hermes-agent/run_agent.py',
    'hermes-webui/server.py',
    'scripts/windows/launch.ps1',
    'scripts/windows/hermes-common.ps1'
)
if ($IncludeRuntime) {
    $mustHave += @(
        'bundle/runtime/manifest.json',
        'bundle/runtime/uv.exe',
        'hermes-agent/venv/Scripts/python.exe',
        'hermes-webui/.venv/Scripts/python.exe'
    )
}
$missing = @()
foreach ($rel in $mustHave) {
    $probe = Join-Path $RepoRoot ($rel -replace '/', '\')
    if (-not (Test-Path $probe)) { $missing += $rel }
}
if ($missing.Count -gt 0) {
    Remove-Item -LiteralPath $OutputPath -Force -ErrorAction SilentlyContinue
    throw "Pack validation failed, missing on disk: $($missing -join ', ')"
}

$mb = [math]::Round((Get-Item -LiteralPath $OutputPath).Length / 1MB, 2)
Write-Host "[hermes] Created: $OutputPath ($mb MB)" -ForegroundColor Green
if ($IncludeRuntime) {
    Write-Host '[hermes] Recipient: unzip and double-click Hermes.bat (no Python download)' -ForegroundColor Cyan
} else {
    Write-Host '[hermes] Recipient: double-click Hermes.bat (first run downloads Python)' -ForegroundColor Cyan
}
