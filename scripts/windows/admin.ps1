<#
.SYNOPSIS
    Optional maintenance: status, stop, restart, offline bundle.
#>
[CmdletBinding()]
param(
    [ValidateSet('Status', 'Stop', 'Restart', 'PrepareOffline')]
    [string]$Action = 'Status'
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'hermes-common.ps1')

switch ($Action) {
    'PrepareOffline' {
        & (Join-Path $PSScriptRoot '..\offline\prepare-offline.ps1')
        exit $LASTEXITCODE
    }
    'Stop' {
        if (Stop-HermesWebUiServer) {
            Write-HermesStep 'Hermes WebUI 已停止'
        } else {
            Write-HermesWarn '未发现运行中的 Hermes 进程'
        }
    }
    'Restart' {
        Write-HermesStep '正在重启 Hermes...'
        if (Restart-HermesApplication) {
            Write-HermesStep "已就绪: $script:HermesAppUrl"
        } else {
            Write-HermesErr '重启失败，请双击 Hermes.bat'
            exit 1
        }
    }
    'Status' {
        Show-HermesStatus
    }
}
