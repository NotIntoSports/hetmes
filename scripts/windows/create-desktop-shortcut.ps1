<#
.SYNOPSIS
    Create Hermes desktop (and optional Start Menu) shortcuts — starts the program, not a URL.
#>
[CmdletBinding()]
param(
    [string]$ShortcutPath = '',
    [string]$RepoRoot = '',
    [string]$StartMenuPath = '',
    [switch]$StartMenu
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'hermes-common.ps1')
if (-not $RepoRoot) { $RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path }
$script:HermesRepoRoot = $RepoRoot
if (-not $ShortcutPath) {
    $ShortcutPath = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Hermes.lnk'
}

$launcherBat = Get-HermesLauncherBat
if (-not (Test-Path $launcherBat)) {
    $launcherBat = Join-Path $RepoRoot 'Hermes.bat'
}

function New-HermesShortcutLink([string]$Path, [string]$Description) {
    $dir = Split-Path $Path -Parent
    if ($dir -and -not (Test-Path $dir)) {
        New-Item -ItemType Directory -Force -Path $dir | Out-Null
    }
    $shell = New-Object -ComObject WScript.Shell
    $shortcut = $shell.CreateShortcut($Path)
    $shortcut.TargetPath = $launcherBat
    $shortcut.Arguments = ''
    $shortcut.WorkingDirectory = $RepoRoot
    $shortcut.WindowStyle = 1
    $shortcut.Description = $Description
    $iconDll = Join-Path $env:SystemRoot 'System32\imageres.dll'
    if (Test-Path $iconDll) {
        $shortcut.IconLocation = "${iconDll},109"
    }
    $shortcut.Save()
    Write-Host "[hermes] Shortcut: $Path" -ForegroundColor Green
    Write-Host "[hermes]   -> $launcherBat" -ForegroundColor DarkGray
}

New-HermesShortcutLink -Path $ShortcutPath -Description '启动 Hermes 智能助手（启动后台服务并打开 Web 界面）'

if ($StartMenu) {
    if ($StartMenuPath) {
        $menuLink = $StartMenuPath
    } else {
        $programs = [Environment]::GetFolderPath('Programs')
        $menuDir = Join-Path $programs 'Hermes'
        New-Item -ItemType Directory -Force -Path $menuDir | Out-Null
        $menuLink = Join-Path $menuDir 'Hermes.lnk'
    }
    New-HermesShortcutLink -Path $menuLink -Description '启动 Hermes 智能助手'
}

Write-Host '[hermes] 双击 Hermes 图标 = 启动程序 + 打开浏览器' -ForegroundColor Cyan
