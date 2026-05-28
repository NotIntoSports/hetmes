<#
.SYNOPSIS
    Bundle portable CPython 3.11.15 + uv + pre-built venvs for offline client zip.
#>
[CmdletBinding()]
param(
    [string]$PythonVersion = '3.11.15',
    [switch]$SkipVenvRebuild
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
. (Join-Path $PSScriptRoot 'hermes-common.ps1')

if (-not (Test-HermesLayout)) {
    throw '缺少 hermes-agent 或 hermes-webui'
}

$runtimeDir = Get-HermesBundledRuntimeDir
$pythonRoot = Join-Path $runtimeDir 'python'
$uvDest = Join-Path $runtimeDir 'uv.exe'
New-Item -ItemType Directory -Force -Path $pythonRoot | Out-Null

Write-HermesStep "准备内置 Python $PythonVersion ..."

$uvCmd = (Get-Command uv -ErrorAction SilentlyContinue).Source
if (-not $uvCmd) {
    throw '未找到 uv，请先安装: https://docs.astral.sh/uv/'
}

& $uvCmd python install $PythonVersion
if ($LASTEXITCODE -ne 0) { throw "uv python install $PythonVersion 失败" }

$installedPy = & $uvCmd python find $PythonVersion 2>$null
if (-not $installedPy -or -not (Test-Path $installedPy)) {
    throw "找不到已安装的 Python $PythonVersion"
}

$pythonDirName = Split-Path $installedPy -Parent | Split-Path -Leaf
$bundledPythonHome = Join-Path $pythonRoot $pythonDirName
if (Test-Path $bundledPythonHome) {
    Remove-Item -LiteralPath $bundledPythonHome -Recurse -Force
}
Copy-Item -LiteralPath (Split-Path $installedPy -Parent) -Destination $bundledPythonHome -Recurse -Force
Copy-Item -LiteralPath $uvCmd -Destination $uvDest -Force

# Drop stdlib/site-packages test fixtures that break Windows path limits during pack.
$prune = @(
    (Join-Path $bundledPythonHome 'Lib\site-packages\pkg_resources\tests'),
    (Join-Path $bundledPythonHome 'Lib\test'),
    (Join-Path $bundledPythonHome 'Lib\idlelib\idle_test')
)
foreach ($dir in $prune) {
    if (Test-Path $dir) { Remove-Item -LiteralPath $dir -Recurse -Force -ErrorAction SilentlyContinue }
}

$manifest = @{
    python_version = $PythonVersion
    python_dir     = "python/$pythonDirName"
    uv_version     = (& $uvDest --version 2>&1 | Out-String).Trim()
    built_at       = (Get-Date).ToUniversalTime().ToString('o')
    platform       = 'windows-x86_64'
}
$manifest | ConvertTo-Json | Set-Content -Path (Join-Path $runtimeDir 'manifest.json') -Encoding UTF8

Write-HermesStep "已复制 Python 到 bundle\runtime\python\$pythonDirName"

if ($SkipVenvRebuild) {
    Initialize-HermesBundledRuntime | Out-Null
    Write-HermesStep '跳过 venv 重建（-SkipVenvRebuild）'
    return
}

$env:UV_PYTHON_INSTALL_DIR = $pythonRoot
$env:UV_PYTHON_DOWNLOADS = 'never'
$env:PATH = "$runtimeDir;$env:PATH"

$agentDir = Get-HermesAgentDir
$agentVenv = Join-Path $agentDir 'venv'
if (Test-Path $agentVenv) {
    Write-HermesStep '重建 hermes-agent\venv（使用内置 Python 3.11.15）...'
    Remove-Item -LiteralPath $agentVenv -Recurse -Force
}

Push-Location $agentDir
try {
    & $uvDest venv venv --python $PythonVersion
    if ($LASTEXITCODE -ne 0) { throw "uv venv 失败 (exit $LASTEXITCODE)" }
    $env:UV_PROJECT_ENVIRONMENT = $agentVenv
    & $uvDest sync --extra all --locked
    if ($LASTEXITCODE -ne 0) {
        Write-HermesWarn 'uv sync --locked 失败，尝试 uv sync --extra all ...'
        & $uvDest sync --extra all
        if ($LASTEXITCODE -ne 0) { throw "uv sync 失败 (exit $LASTEXITCODE)" }
    }
} finally {
    Pop-Location
}

Initialize-HermesBundledRuntime | Out-Null
if (-not (Test-HermesAgentRuntimeReady)) {
    throw 'Agent 虚拟环境重建后仍未就绪'
}

$webuiVenv = Join-Path (Get-HermesWebUiDir) '.venv'
if (Test-Path $webuiVenv) {
    Remove-Item -LiteralPath $webuiVenv -Recurse -Force
}
Write-HermesStep '重建 hermes-webui\.venv ...'
Install-HermesWebUiNative

if (-not (Test-HermesWebUiRuntimeReady)) {
    throw 'WebUI 虚拟环境重建后仍未就绪'
}

Initialize-HermesBundledRuntime | Out-Null
Write-Host ''
Write-HermesStep '内置运行环境已就绪，可执行 pack-client.ps1 -IncludeRuntime 打包'
Write-Host "  Python: $(Get-HermesBundledPythonHome)" -ForegroundColor DarkGray
Write-Host "  Agent:  $(Get-HermesAgentPython)" -ForegroundColor DarkGray
Write-Host "  WebUI:  $(Get-HermesWebUiPython)" -ForegroundColor DarkGray
