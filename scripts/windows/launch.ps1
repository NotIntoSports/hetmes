<#
.SYNOPSIS
    Hermes 唯一入口 — 首次自动配置环境，之后直接启动 WebUI + Agent。
#>
[CmdletBinding()]
param(
    [switch]$Quiet,
    [switch]$FromShortcut
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
. (Join-Path $PSScriptRoot 'hermes-common.ps1')

if ($FromShortcut) { $Quiet = $false }

function Write-HermesLaunchStep {
    param([int]$Step, [int]$Total, [string]$Message)
    if ($Quiet) { return }
    Write-Host "  [$Step/$Total] $Message" -ForegroundColor Cyan
}

try {
    Initialize-HermesBundledRuntime | Out-Null

    if ($FromShortcut) {
        Write-Host ''
        Write-Host '========================================' -ForegroundColor Green
        Write-Host '  Hermes' -ForegroundColor Green
        Write-Host '========================================' -ForegroundColor Green
        Write-Host "  目录: $script:HermesRepoRoot"
        Write-Host '  首次运行会自动配置环境，以后直接启动' -ForegroundColor DarkGray
        Write-Host ''
    }

    Write-HermesLaunchStep -Step 1 -Total 4 -Message '检查程序文件...'
    if (-not (Test-HermesLayout)) {
        Show-HermesUserMessage -Text @"
程序文件不完整。

请确认文件夹内包含 hermes-agent 和 hermes-webui。
当前路径：$script:HermesRepoRoot
"@ -Icon Error
        exit 1
    }

    Write-HermesLaunchStep -Step 2 -Total 4 -Message '检查运行环境（仅首次需要配置，约 10-30 分钟）...'
    if (-not $Quiet) {
        Write-Host '  >> 正在检测 Python 与依赖…' -ForegroundColor DarkGray
    }
    if (-not (Test-HermesRuntimeReadyNative)) {
        if (-not $Quiet) {
            Write-Host ''
            Write-Host '  >> 首次运行：正在配置 Python 与依赖（不是重复安装），请保持联网…' -ForegroundColor Yellow
            Write-Host ''
        }
        $logPath = Join-Path $env:TEMP ("hermes-setup-{0}.log" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
        if (-not (Invoke-HermesClientSetup -LogPath $logPath)) {
            Show-HermesUserMessage -Text @"
环境配置失败。请保持联网后再次双击 Hermes.bat。

日志：$logPath
"@ -Icon Error
            exit 1
        }
    } elseif (-not (Test-HermesClientInstalled)) {
        Set-HermesClientInstalled
        $desk = Join-Path (Get-HermesUserDesktopPath) 'Hermes.lnk'
        if (-not (Test-Path $desk)) {
            $menu = Join-Path (Get-HermesUserProgramsPath) 'Hermes\Hermes.lnk'
            Install-HermesShortcuts -DesktopPath $desk -StartMenuPath $menu -StartMenu
        }
    }

    Write-HermesLaunchStep -Step 3 -Total 4 -Message '启动 Hermes WebUI（聊天时调用 Agent）...'
    if (Test-HermesWebUiHealthy) {
        Write-HermesStep 'WebUI 已在运行'
    } elseif (-not (Start-HermesApplication -AllowRepair -ShowProgress:$FromShortcut)) {
        Show-HermesUserMessage -Text @"
启动超时。请再次双击 Hermes.bat。

日志：$(Get-HermesServerLogPath)
"@ -Icon Warning
        exit 1
    }

    Write-HermesLaunchStep -Step 4 -Total 4 -Message '打开浏览器...'
    Open-HermesBrowser

    if ($FromShortcut) {
        Write-Host ''
        Write-Host "  完成: $script:HermesAppUrl" -ForegroundColor Green
        Write-Host '  关闭此窗口不影响运行；再次双击可重新打开浏览器。' -ForegroundColor DarkGray
        Write-Host ''
        Start-Sleep -Seconds 4
    }
} catch {
    if (-not $Quiet) { Write-HermesErr $_.Exception.Message }
    Show-HermesUserMessage -Text "启动失败：$($_.Exception.Message)`n`n请保持联网后再次双击 Hermes.bat。" -Icon Error
    exit 1
}
