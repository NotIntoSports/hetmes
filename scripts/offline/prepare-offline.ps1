<#
.SYNOPSIS
    Build bundle/offline/wheels for air-gapped Windows installs (run once with network).
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
. (Join-Path $PSScriptRoot '..\windows\hermes-common.ps1')

Write-Host '[hermes] 构建离线依赖包（Windows 原生，约 10-30 分钟）...' -ForegroundColor Cyan

if (-not (Test-HermesLayout)) {
    Write-Error '文件夹不完整，缺少 hermes-agent 或 hermes-webui'
    exit 1
}

if (-not (Test-HermesRuntimeReadyNative)) {
    Write-Host '[hermes] 先配置运行环境...' -ForegroundColor Yellow
    if (-not (Invoke-HermesClientSetup)) {
        Write-Error '环境配置失败，请先双击 Hermes.bat 完成首次安装'
        exit 1
    }
}

$bundleDir = Join-Path $script:HermesRepoRoot 'bundle\offline'
$wheelsDir = Join-Path $bundleDir 'wheels'
New-Item -ItemType Directory -Force -Path $wheelsDir | Out-Null

$agentPy = Get-HermesAgentPython
$webuiPy = Get-HermesWebUiPython
if (-not $agentPy -or -not $webuiPy) {
    Write-Error '虚拟环境未就绪'
    exit 1
}

Write-Host '[hermes] 下载 Agent 依赖 wheels...' -ForegroundColor Cyan
Push-Location (Get-HermesAgentDir)
try {
    & $agentPy -m pip download -d $wheelsDir -e '.[all]'
    if ($LASTEXITCODE -ne 0) { throw "Agent pip download failed (exit $LASTEXITCODE)" }
} finally {
    Pop-Location
}

Write-Host '[hermes] 下载 WebUI 依赖 wheels...' -ForegroundColor Cyan
$req = Join-Path (Get-HermesWebUiDir) 'requirements.txt'
& $webuiPy -m pip download -d $wheelsDir -r $req
if ($LASTEXITCODE -ne 0) { throw "WebUI pip download failed (exit $LASTEXITCODE)" }

$wheelCount = (Get-ChildItem $wheelsDir -Filter '*.whl' -ErrorAction SilentlyContinue).Count
$readyFile = Join-Path $bundleDir '.ready'
@{
    built_at     = (Get-Date).ToUniversalTime().ToString('o')
    platform     = 'windows-native'
    wheels_count = $wheelCount
} | ConvertTo-Json | Set-Content -Path $readyFile -Encoding UTF8

Write-Host "[hermes] 完成。共 $wheelCount 个 wheel 文件。" -ForegroundColor Green
Write-Host '[hermes] 打包整个文件夹即可发给他人（对方仍需双击 Hermes.bat 首次配置）。' -ForegroundColor Cyan
