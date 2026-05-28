# Shared helpers for Hermes Windows client (install + launch).
$script:HermesRepoRoot = if ($PSScriptRoot -match 'scripts\\windows$') {
    (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
} else {
    $PSScriptRoot
}
$script:HermesPort = 8787
$script:HermesHealthUrl = "http://127.0.0.1:${script:HermesPort}/health"
$script:HermesAppUrl = "http://localhost:${script:HermesPort}"
$script:HermesInstallMarker = Join-Path $script:HermesRepoRoot '.install\client.json'
$script:HermesLastFailureReason = $null
$script:HermesLastFailureMessage = $null

function Initialize-HermesConsoleEncoding {
    if ($script:HermesConsoleEncodingReady) { return }
    try {
        chcp 65001 | Out-Null
        $utf8 = [System.Text.UTF8Encoding]::new($false)
        [Console]::OutputEncoding = $utf8
        [Console]::InputEncoding = $utf8
        $OutputEncoding = $utf8
    } catch {
        # Older hosts may reject UTF-8; install can still proceed.
    }
    $script:HermesConsoleEncodingReady = $true
}

Initialize-HermesConsoleEncoding

$script:HermesInstallProgressEnabled = $false
$script:HermesInstallDetails = @()
$script:HermesInstallDisplayReady = $false
$script:HermesInstallLogPath = $null

function Format-HermesProgressBar {
    param([int]$Percent, [int]$Width = 36)
    $filled = [Math]::Min($Width, [Math]::Max(0, [int][Math]::Round($Width * $Percent / 100.0)))
    return ('=' * $filled) + ('-' * ($Width - $filled))
}

function Enable-HermesInstallProgress {
    param([string]$LogPath = '')
    $script:HermesInstallProgressEnabled = $true
    $script:HermesInstallDetails = @()
    $script:HermesInstallDisplayReady = $false
    if ($LogPath) {
        $script:HermesInstallLogPath = $LogPath
        New-Item -ItemType File -Force -Path $LogPath | Out-Null
    }
}

function Write-HermesInstallLog {
    param([string]$Line)
    if (-not $script:HermesInstallLogPath) { return }
    Add-Content -LiteralPath $script:HermesInstallLogPath -Value $Line -Encoding UTF8 -ErrorAction SilentlyContinue
}

function Initialize-HermesInstallDisplay {
    if ($script:HermesInstallDisplayReady) { return }
    Write-Host ''
    Write-Host '  --- 安装进度 ---' -ForegroundColor DarkGray
    $script:HermesInstallUseCursor = $true
    try {
        1..8 | ForEach-Object { Write-Host (' ' * 78) }
        $script:HermesInstallDisplayTop = [Console]::CursorTop - 8
    } catch {
        $script:HermesInstallUseCursor = $false
    }
    $script:HermesInstallDisplayReady = $true
}

function Update-HermesInstallProgress {
    param(
        [int]$Percent,
        [string]$Status,
        [string]$Detail = ''
    )
    if (-not $script:HermesInstallProgressEnabled) {
        Write-HermesStep $Status
        return
    }
    $label = if ($Detail -and $Detail.Trim()) { $Detail.Trim() } elseif ($Status) { $Status.Trim() } else { '' }
    if ($label -and ($script:HermesInstallDetails -notcontains $label)) {
        $script:HermesInstallDetails = ,$label + @($script:HermesInstallDetails)
        if ($script:HermesInstallDetails.Count -gt 6) {
            $script:HermesInstallDetails = $script:HermesInstallDetails[0..5]
        }
    }
    $Percent = [Math]::Max(0, [Math]::Min(100, $Percent))
    Initialize-HermesInstallDisplay
    $bar = Format-HermesProgressBar -Percent $Percent
    $lines = @(
        "  [$bar]  $($Percent.ToString().PadLeft(3))%",
        "  当前: $Status",
        '  已完成:'
    )
    if ($script:HermesInstallDetails.Count -eq 0) {
        $lines += '    (等待中...)'
    } else {
        foreach ($d in $script:HermesInstallDetails) {
            $lines += "    - $d"
        }
    }
    while ($lines.Count -lt 8) { $lines += (' ' * 78) }
    if ($script:HermesInstallUseCursor) {
        try {
            [Console]::SetCursorPosition(0, $script:HermesInstallDisplayTop)
            foreach ($line in $lines[0..7]) {
                Write-Host ($line.PadRight(78))
            }
        } catch {
            $script:HermesInstallUseCursor = $false
            foreach ($line in $lines[0..2]) { Write-Host $line }
            foreach ($d in $script:HermesInstallDetails) { Write-Host "    - $d" }
        }
    } else {
        foreach ($line in $lines[0..2]) { Write-Host $line }
        foreach ($d in $script:HermesInstallDetails) { Write-Host "    - $d" }
    }
    Write-HermesInstallLog "[progress] $Percent% $Status $Detail"
}

function Complete-HermesInstallProgress {
    param([string]$Status = '安装完成')
    if (-not $script:HermesInstallProgressEnabled) { return }
    Update-HermesInstallProgress -Percent 100 -Status $Status -Detail '全部组件已就绪'
    Write-Host ''
    $script:HermesInstallProgressEnabled = $false
}

function Write-HermesStep([string]$Message) {
    Write-Host "[hermes] $Message" -ForegroundColor Cyan
}

function Write-HermesWarn([string]$Message) {
    Write-Host "[hermes] $Message" -ForegroundColor Yellow
}

function Write-HermesErr([string]$Message) {
    Write-Host "[hermes] $Message" -ForegroundColor Red
}

function Set-HermesFailure([string]$Reason, [string]$MessageZh) {
    $script:HermesLastFailureReason = $Reason
    $script:HermesLastFailureMessage = $MessageZh
    Write-HermesErr $MessageZh
}

function Clear-HermesFailure {
    $script:HermesLastFailureReason = $null
    $script:HermesLastFailureMessage = $null
}

function Show-HermesUserMessage {
    param(
        [string]$Text,
        [string]$Title = 'Hermes',
        [ValidateSet('Information', 'Warning', 'Error')]
        [string]$Icon = 'Information'
    )
    Add-Type -AssemblyName System.Windows.Forms
    $iconEnum = [System.Windows.Forms.MessageBoxIcon]::$Icon
    [void][System.Windows.Forms.MessageBox]::Show(
        $Text,
        $Title,
        [System.Windows.Forms.MessageBoxButtons]::OK,
        $iconEnum
    )
}

function Test-HermesAdmin {
    $current = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
    return $current.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-HermesLoggedOnUserProfile {
    if (-not (Test-HermesAdmin)) {
        return $env:USERPROFILE
    }
    try {
        $fullName = (Get-CimInstance Win32_ComputerSystem -ErrorAction Stop).UserName
        if ($fullName -match '\\([^\\]+)$') {
            $shortName = $Matches[1]
            $profile = Get-CimInstance Win32_UserProfile -ErrorAction Stop |
                Where-Object { -not $_.Special -and $_.LocalPath -like "*\$shortName" } |
                Select-Object -First 1 -ExpandProperty LocalPath
            if ($profile) { return $profile }
        }
    } catch {
        # Fall back below.
    }
    return $env:USERPROFILE
}

function Get-HermesUserShellFolder {
    param(
        [ValidateSet('Desktop', 'Programs')]
        [string]$Name
    )
    if (-not (Test-HermesAdmin)) {
        return [Environment]::GetFolderPath($Name)
    }
    $profile = Get-HermesLoggedOnUserProfile
    try {
        $userProfile = Get-CimInstance Win32_UserProfile -ErrorAction Stop |
            Where-Object { $_.LocalPath -eq $profile } |
            Select-Object -First 1
        if ($userProfile -and $userProfile.SID) {
            $regKey = "Registry::HKEY_USERS\$($userProfile.SID)\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders"
            $raw = (Get-ItemProperty -LiteralPath $regKey -Name $Name -ErrorAction SilentlyContinue).$Name
            if ($raw) {
                $expanded = [Environment]::ExpandEnvironmentVariables($raw)
                $expanded = $expanded -replace '%USERPROFILE%', $profile
                $parent = Split-Path $expanded -Parent
                if ($parent -and (Test-Path $parent)) { return $expanded.TrimEnd('\') }
            }
        }
    } catch {
        # Fall back below.
    }
    if ($Name -eq 'Programs') {
        return Join-Path $profile 'AppData\Roaming\Microsoft\Windows\Start Menu\Programs'
    }
    return Join-Path $profile 'Desktop'
}

function Get-HermesUserDesktopPath {
    return Get-HermesUserShellFolder -Name 'Desktop'
}

function Get-HermesUserProgramsPath {
    return Get-HermesUserShellFolder -Name 'Programs'
}

function Test-HermesOfflineBundleReady {
    $ready = Join-Path $script:HermesRepoRoot 'bundle\offline\.ready'
    $wheels = Join-Path $script:HermesRepoRoot 'bundle\offline\wheels'
    return (Test-Path $ready) -and (Test-Path $wheels) -and ((Get-ChildItem $wheels -Filter '*.whl' -ErrorAction SilentlyContinue).Count -gt 0)
}

function Get-HermesBundledRuntimeDir {
    return Join-Path $script:HermesRepoRoot 'bundle\runtime'
}

function Get-HermesBundledRuntimeManifest {
    $path = Join-Path (Get-HermesBundledRuntimeDir) 'manifest.json'
    if (-not (Test-Path $path)) { return $null }
    try {
        return Get-Content $path -Raw -Encoding UTF8 | ConvertFrom-Json
    } catch {
        return $null
    }
}

function Get-HermesBundledPythonHome {
    $manifest = Get-HermesBundledRuntimeManifest
    if ($manifest -and $manifest.python_dir) {
        $candidate = Join-Path (Get-HermesBundledRuntimeDir) ($manifest.python_dir -replace '/', '\')
        if (Test-Path (Join-Path $candidate 'python.exe')) { return $candidate }
    }
    $pythonRoot = Join-Path (Get-HermesBundledRuntimeDir) 'python'
    if (-not (Test-Path $pythonRoot)) { return $null }
    $dir = Get-ChildItem -LiteralPath $pythonRoot -Directory -ErrorAction SilentlyContinue |
        Where-Object { Test-Path (Join-Path $_.FullName 'python.exe') } |
        Select-Object -First 1
    if ($dir) { return $dir.FullName }
    return $null
}

function Get-HermesBundledUv {
    $uv = Join-Path (Get-HermesBundledRuntimeDir) 'uv.exe'
    if (Test-Path $uv) { return $uv }
    return $null
}

function Test-HermesBundledRuntimeReady {
    $pythonHome = Get-HermesBundledPythonHome
    return ($null -ne $pythonHome) -and (Test-Path (Join-Path $pythonHome 'python.exe'))
}

function Set-HermesBundledRuntimeEnv {
    if (-not (Test-HermesBundledRuntimeReady)) { return $false }
    $pythonRoot = Join-Path (Get-HermesBundledRuntimeDir) 'python'
    $env:UV_PYTHON_INSTALL_DIR = $pythonRoot
    $env:UV_PYTHON_DOWNLOADS = 'never'
    $bundledUv = Get-HermesBundledUv
    if ($bundledUv) {
        $uvDir = Split-Path $bundledUv -Parent
        if ($env:PATH -notlike "*$uvDir*") {
            $env:PATH = "$uvDir;$env:PATH"
        }
    }
    return $true
}

function Repair-HermesBundledVenvPaths {
    if (-not (Test-HermesBundledRuntimeReady)) { return }
    $pythonHome = Get-HermesBundledPythonHome
    $agentPy = Join-Path (Get-HermesAgentDir) 'venv\Scripts\python.exe'
    $webuiVenv = Join-Path (Get-HermesWebUiDir) '.venv'
    $targets = @(
        @{ Path = Join-Path (Get-HermesAgentDir) 'venv\pyvenv.cfg'; IsWebUi = $false },
        @{ Path = Join-Path (Get-HermesWebUiDir) '.venv\pyvenv.cfg'; IsWebUi = $true }
    )
    foreach ($target in $targets) {
        if (-not (Test-Path $target.Path)) { continue }
        $lines = Get-Content -LiteralPath $target.Path -Encoding UTF8
        $out = foreach ($line in $lines) {
            if ($line -match '^home = ') { "home = $pythonHome" }
            elseif ($target.IsWebUi -and $line -match '^executable = ') { "executable = $agentPy" }
            elseif ($target.IsWebUi -and $line -match '^command = ') { "command = $agentPy -m venv $webuiVenv" }
            else { $line }
        }
        Set-Content -LiteralPath $target.Path -Value $out -Encoding UTF8
    }
}

function Initialize-HermesBundledRuntime {
    if (-not (Test-HermesBundledRuntimeReady)) { return $false }
    Set-HermesBundledRuntimeEnv | Out-Null
    Repair-HermesBundledVenvPaths
    return $true
}

function Test-HermesLayout {
    return (Test-Path (Join-Path $script:HermesRepoRoot 'hermes-webui\server.py')) -and
        (Test-Path (Join-Path $script:HermesRepoRoot 'hermes-agent\run_agent.py'))
}

function Get-HermesAgentDir {
    return Join-Path $script:HermesRepoRoot 'hermes-agent'
}

function Get-HermesWebUiDir {
    return Join-Path $script:HermesRepoRoot 'hermes-webui'
}

function Get-HermesAgentPython {
    $py = Join-Path (Get-HermesAgentDir) 'venv\Scripts\python.exe'
    if (Test-Path $py) { return $py }
    return $null
}

function Get-HermesWebUiPython {
    $py = Join-Path (Get-HermesWebUiDir) '.venv\Scripts\python.exe'
    if (Test-Path $py) { return $py }
    return $null
}

function Test-HermesAgentRuntimeReady {
    $agentPy = Get-HermesAgentPython
    if (-not $agentPy) { return $false }
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'SilentlyContinue'
    try {
        & $agentPy -c "from run_agent import AIAgent" 2>$null | Out-Null
        return ($LASTEXITCODE -eq 0)
    } catch {
        return $false
    } finally {
        $ErrorActionPreference = $prevEap
    }
}

function Test-HermesWebUiRuntimeReady {
    $webuiPy = Get-HermesWebUiPython
    if (-not $webuiPy) { return $false }
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'SilentlyContinue'
    try {
        & $webuiPy -c "import yaml" 2>$null | Out-Null
        return ($LASTEXITCODE -eq 0)
    } catch {
        return $false
    } finally {
        $ErrorActionPreference = $prevEap
    }
}

function Test-HermesRuntimeReadyNative {
    return (Test-HermesAgentRuntimeReady) -and (Test-HermesWebUiRuntimeReady)
}

function Invoke-HermesAgentInstallStage {
    param([string]$Stage)
    $agentInstall = Join-Path (Get-HermesAgentDir) 'scripts\install.ps1'
    if (-not (Test-Path $agentInstall)) {
        throw "缺少 $agentInstall"
    }
    $lines = @(
        & powershell -NoProfile -ExecutionPolicy Bypass -File $agentInstall `
            -InstallDir (Get-HermesAgentDir) `
            -Stage $Stage `
            -SkipSetup `
            -NonInteractive `
            -Json 2>&1
    )
    $exitCode = $LASTEXITCODE
    $jsonLine = @($lines | Where-Object { "$_" -match '^\s*\{' }) | Select-Object -Last 1
    if ($jsonLine) {
        $result = ($jsonLine | Out-String).Trim() | ConvertFrom-Json
        if ($result.ok) { return 0 }
        throw "Agent 配置阶段失败 ($Stage): $($result.reason)"
    }
    if ($exitCode -ne 0) { return $exitCode }
    return 0
}

function Install-HermesAgentNative {
    Initialize-HermesBundledRuntime | Out-Null
    if (Test-HermesAgentRuntimeReady) {
        Write-HermesStep 'Hermes Agent 环境已就绪'
        return
    }
    $stages = @(
        @{ Percent = 12; Status = '配置包管理器'; Detail = 'uv'; Stage = 'uv' },
        @{ Percent = 20; Status = '配置 Python'; Detail = 'Python 3.11+'; Stage = 'python' },
        @{ Percent = 28; Status = '配置 Git'; Detail = 'Git for Windows'; Stage = 'git' },
        @{ Percent = 36; Status = '创建虚拟环境'; Detail = 'hermes-agent\venv'; Stage = 'venv' },
        @{ Percent = 45; Status = '配置 Agent 依赖'; Detail = '首次约 5-15 分钟'; Stage = 'dependencies' }
    )
    if (Test-HermesBundledRuntimeReady) {
        $stages = @($stages | Where-Object { $_.Stage -notin @('uv', 'python') })
        if ($script:HermesInstallProgressEnabled) {
            Update-HermesInstallProgress -Percent 18 -Status '使用内置 Python' -Detail 'CPython 3.11.15（免下载）'
        } else {
            Write-HermesStep '使用内置 Python 3.11.15（免下载）'
        }
    }
    foreach ($item in $stages) {
        if ($script:HermesInstallProgressEnabled) {
            Update-HermesInstallProgress -Percent $item.Percent -Status $item.Status -Detail $item.Detail
        } else {
            Write-HermesStep $item.Status
        }
        $code = Invoke-HermesAgentInstallStage -Stage $item.Stage
        if ($code -ne 0) {
            throw "Agent 配置阶段失败: $($item.Stage) (exit $code)"
        }
    }
    if (-not (Test-HermesAgentRuntimeReady)) {
        throw 'Agent 虚拟环境未创建成功'
    }
}

function Write-HermesWebUiEnvIfMissing {
    $envFile = Join-Path (Get-HermesWebUiDir) '.env'
    if (Test-Path $envFile) { return }
    $agentDir = Get-HermesAgentDir
    $hermesHome = Join-Path $env:LOCALAPPDATA 'hermes'
    $content = @(
        "HERMES_WEBUI_AGENT_DIR=$agentDir",
        'HERMES_WEBUI_HOST=127.0.0.1',
        'HERMES_WEBUI_PORT=8787',
        "HERMES_HOME=$hermesHome",
        "HERMES_WEBUI_STATE_DIR=$hermesHome\webui"
    ) -join "`n"
    Set-Content -Path $envFile -Value $content -Encoding UTF8
}

function Install-HermesWebUiNative {
    $webuiDir = Get-HermesWebUiDir
    $agentPy = Get-HermesAgentPython
    if (-not $agentPy) {
        throw 'Agent 环境未就绪，无法安装 WebUI'
    }
    $venvDir = Join-Path $webuiDir '.venv'
    $venvPy = Join-Path $venvDir 'Scripts\python.exe'
    if (-not (Test-Path $venvPy)) {
        & $agentPy -m venv $venvDir
        $venvPy = Join-Path $venvDir 'Scripts\python.exe'
    }
    & $venvPy -m pip install -q -U pip setuptools wheel 2>$null
    $req = Join-Path $webuiDir 'requirements.txt'
    if (Test-HermesOfflineBundleReady) {
        $wheels = Join-Path $script:HermesRepoRoot 'bundle\offline\wheels'
        & $venvPy -m pip install -q --no-index --find-links $wheels -r $req
    } else {
        & $venvPy -m pip install -q -r $req
    }
    if ($LASTEXITCODE -ne 0) {
        Write-HermesWarn 'WebUI 依赖安装失败，正在重试...'
        & $venvPy -m pip install -r $req
        if ($LASTEXITCODE -ne 0) {
            throw 'WebUI 依赖安装失败，请检查网络后重试'
        }
    }
    if (-not (Test-HermesWebUiRuntimeReady)) {
        throw 'WebUI 虚拟环境未就绪'
    }
    Write-HermesWebUiEnvIfMissing
}

function Install-HermesNative {
    if (-not (Test-HermesAgentRuntimeReady)) {
        Install-HermesAgentNative
    }
    if (-not (Test-HermesWebUiRuntimeReady)) {
        if ($script:HermesInstallProgressEnabled) {
            Update-HermesInstallProgress -Percent 72 -Status '配置 Web 界面' -Detail 'hermes-webui'
        } else {
            Write-HermesStep '配置 Web 界面...'
        }
        Install-HermesWebUiNative
    }
    if ($script:HermesInstallProgressEnabled) {
        Update-HermesInstallProgress -Percent 82 -Status '环境就绪' -Detail 'Windows 原生'
    }
}

function Repair-HermesRuntimeEnvironment {
    Write-HermesStep '正在补全运行环境...'
    try {
        Install-HermesNative
        return (Test-HermesRuntimeReadyNative)
    } catch {
        Write-HermesWarn "环境补全失败: $($_.Exception.Message)"
        return $false
    }
}

function Get-HermesServerLogPath {
    $dir = Join-Path $env:LOCALAPPDATA 'hermes'
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    return Join-Path $dir 'webui-server.log'
}

function Start-HermesWebUiServer {
    if (Test-HermesWebUiHealthy) { return $true }
    $startPs1 = Join-Path (Get-HermesWebUiDir) 'start.ps1'
    if (-not (Test-Path $startPs1)) {
        throw "缺少 $startPs1"
    }
    Write-HermesWebUiEnvIfMissing
    $logFile = Get-HermesServerLogPath
    $agentDir = Get-HermesAgentDir
    Write-HermesStep '正在启动 Hermes WebUI（会调用 hermes-agent）...'
    $inner = @"
`$ErrorActionPreference = 'Continue'
`$env:HERMES_WEBUI_AGENT_DIR = '$agentDir'
`$log = '$logFile'
"[`$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] Hermes WebUI starting..." | Out-File -FilePath `$log -Append -Encoding UTF8
try {
  & '$startPs1' *>> `$log 2>&1
} catch {
  "`$(`$_.Exception.Message)" | Out-File -FilePath `$log -Append -Encoding UTF8
}
"@
    Start-Process -FilePath 'powershell.exe' -ArgumentList @(
        '-NoProfile', '-ExecutionPolicy', 'Bypass',
        '-WindowStyle', 'Hidden',
        '-Command', $inner
    ) -WorkingDirectory (Get-HermesWebUiDir) -WindowStyle Hidden | Out-Null
    return $true
}

function Wait-HermesHealthyWithProgress {
    param(
        [int]$Seconds = 120,
        [switch]$ShowProgress
    )
    $deadline = (Get-Date).AddSeconds($Seconds)
    $tick = 0
    while ((Get-Date) -lt $deadline) {
        if (Test-HermesWebUiHealthy) { return $true }
        if ($ShowProgress -and ($tick % 3 -eq 0)) {
            Write-Host '  ... 等待 WebUI 就绪（约 10-60 秒）' -ForegroundColor DarkGray
        }
        $tick++
        Start-Sleep -Seconds 2
    }
    return $false
}

function Start-HermesApplication {
    param(
        [switch]$AllowRepair,
        [switch]$ShowProgress
    )
    if (Test-HermesWebUiHealthy) {
        return $true
    }

    if ($AllowRepair -and -not (Test-HermesRuntimeReadyNative)) {
        if (-not (Repair-HermesRuntimeEnvironment)) {
            return $false
        }
    }

    try {
        Start-HermesWebUiServer | Out-Null
    } catch {
        if (-not $AllowRepair) { throw }
        Write-HermesWarn '服务启动失败，尝试补全环境后重试...'
        if (-not (Repair-HermesRuntimeEnvironment)) { throw }
        Start-HermesWebUiServer | Out-Null
    }

    Write-HermesStep '等待 WebUI 就绪...'
    return (Wait-HermesHealthyWithProgress -Seconds 120 -ShowProgress:$ShowProgress)
}

function Set-HermesClientInstalled {
    $dir = Split-Path $script:HermesInstallMarker -Parent
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $payload = @{
        version      = 1
        repo_root    = $script:HermesRepoRoot
        installed_at = (Get-Date).ToUniversalTime().ToString('o')
    } | ConvertTo-Json
    Set-Content -Path $script:HermesInstallMarker -Value $payload -Encoding UTF8
}

function Get-HermesLauncherBat {
    return Join-Path $script:HermesRepoRoot 'Hermes.bat'
}

function Invoke-HermesClientSetup {
    param(
        [switch]$SkipShortcuts,
        [string]$LogPath = ''
    )
    if (Test-HermesRuntimeReadyNative) {
        if (-not (Test-HermesClientInstalled)) {
            Set-HermesClientInstalled
        }
        if (-not $SkipShortcuts) {
            $desk = Join-Path (Get-HermesUserDesktopPath) 'Hermes.lnk'
            if (-not (Test-Path $desk)) {
                $menu = Join-Path (Get-HermesUserProgramsPath) 'Hermes\Hermes.lnk'
                Install-HermesShortcuts -DesktopPath $desk -StartMenuPath $menu -StartMenu
            }
        }
        return $true
    }

    if ($LogPath) {
        Enable-HermesInstallProgress -LogPath $LogPath
    }
    Update-HermesInstallProgress -Percent 2 -Status '首次配置' -Detail 'Python 与依赖（仅首次）'
    Install-HermesNative
    if (-not $SkipShortcuts) {
        Update-HermesInstallProgress -Percent 88 -Status '创建桌面快捷方式' -Detail 'Hermes.lnk'
        $desk = Join-Path (Get-HermesUserDesktopPath) 'Hermes.lnk'
        $menu = Join-Path (Get-HermesUserProgramsPath) 'Hermes\Hermes.lnk'
        Install-HermesShortcuts -DesktopPath $desk -StartMenuPath $menu -StartMenu
    }
    Set-HermesClientInstalled
    if ($script:HermesInstallProgressEnabled) {
        Complete-HermesInstallProgress -Status '环境配置完成'
    }
    return (Test-HermesRuntimeReadyNative)
}

function Test-HermesClientInstalled {
    if (-not (Test-Path $script:HermesInstallMarker)) { return $false }
    try {
        $data = Get-Content $script:HermesInstallMarker -Raw -Encoding UTF8 | ConvertFrom-Json
        return $data.repo_root -eq $script:HermesRepoRoot
    } catch {
        return $false
    }
}

function Test-HermesWebUiHealthy {
    try {
        $r = Invoke-WebRequest -Uri $script:HermesHealthUrl -UseBasicParsing -TimeoutSec 3
        return $r.StatusCode -eq 200
    } catch {
        return $false
    }
}

function Stop-HermesWebUiServer {
    $stopped = $false
    try {
        $conns = @(Get-NetTCPConnection -LocalPort $script:HermesPort -State Listen -ErrorAction SilentlyContinue)
        foreach ($c in $conns) {
            if ($c.OwningProcess -gt 0) {
                Stop-Process -Id $c.OwningProcess -Force -ErrorAction SilentlyContinue
                $stopped = $true
            }
        }
    } catch {
        $pattern = ":$($script:HermesPort)\s"
        netstat -ano | Select-String $pattern | ForEach-Object {
            if ($_ -match '\s(\d+)\s*$') {
                taskkill /PID $Matches[1] /F 2>$null | Out-Null
                $stopped = $true
            }
        }
    }
    return $stopped
}

function Show-HermesStatus {
    if (Test-HermesWebUiHealthy) {
        Write-HermesStep "运行中: $script:HermesAppUrl"
        return
    }
    Write-HermesWarn 'WebUI 未运行'
    if (Test-HermesRuntimeReadyNative) {
        Write-HermesStep '环境已就绪，双击 Hermes.bat 即可启动'
    } else {
        Write-HermesWarn '环境未配置，双击 Hermes.bat 完成首次配置'
    }
}

function Restart-HermesApplication {
    Stop-HermesWebUiServer | Out-Null
    Start-Sleep -Seconds 2
    return (Start-HermesApplication -AllowRepair)
}

function Wait-HermesHealthy([int]$Seconds = 90) {
    $deadline = (Get-Date).AddSeconds($Seconds)
    while ((Get-Date) -lt $deadline) {
        if (Test-HermesWebUiHealthy) { return $true }
        Start-Sleep -Seconds 2
    }
    return $false
}

function Show-HermesUserConfirm {
    param(
        [string]$Text,
        [string]$Title = 'Hermes'
    )
    Add-Type -AssemblyName System.Windows.Forms
    $result = [System.Windows.Forms.MessageBox]::Show(
        $Text,
        $Title,
        [System.Windows.Forms.MessageBoxButtons]::YesNo,
        [System.Windows.Forms.MessageBoxIcon]::Question
    )
    return $result -eq [System.Windows.Forms.DialogResult]::Yes
}

function Start-HermesInstallProgram {
    param([string]$Reason = '')
    $installBat = Get-HermesLauncherBat
    if (-not (Test-Path $installBat)) {
        Show-HermesUserMessage -Text @"
无法找到启动程序 Hermes.bat。
当前路径：$script:HermesRepoRoot
"@ -Icon Error
        return $false
    }
    $prompt = if ($Reason) { "$Reason`n`n是否现在运行安装程序？" } else { '是否现在运行安装程序？' }
    if (-not (Show-HermesUserConfirm $prompt)) {
        return $false
    }
    Start-Process -FilePath $installBat -WorkingDirectory $script:HermesRepoRoot
    Show-HermesUserMessage -Text @'
已打开 Hermes。

首次运行会自动配置环境（约 10–30 分钟），完成后自动打开浏览器。
'@ -Icon Information
    return $true
}

function Open-HermesBrowser {
    Start-Process $script:HermesAppUrl | Out-Null
}

function Install-HermesShortcuts {
    param(
        [string]$DesktopPath = '',
        [string]$StartMenuPath = '',
        [switch]$StartMenu
    )
    $helper = Join-Path $script:HermesRepoRoot 'scripts\windows\create-desktop-shortcut.ps1'
    if (-not (Test-Path $helper)) { throw "Missing $helper" }
    if (-not $DesktopPath) {
        $DesktopPath = Join-Path (Get-HermesUserDesktopPath) 'Hermes.lnk'
    }
    if ($StartMenu -and -not $StartMenuPath) {
        $StartMenuPath = Join-Path (Get-HermesUserProgramsPath) 'Hermes\Hermes.lnk'
    }
    $args = @(
        '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $helper,
        '-RepoRoot', $script:HermesRepoRoot,
        '-ShortcutPath', $DesktopPath
    )
    if ($StartMenu) {
        $args += '-StartMenu'
        if ($StartMenuPath) {
            $args += '-StartMenuPath'
            $args += $StartMenuPath
        }
    }
    & powershell @args
    if ($LASTEXITCODE -ne 0) {
        throw "创建桌面快捷方式失败 (exit $LASTEXITCODE)。目标: $DesktopPath"
    }
    if (-not (Test-Path $DesktopPath)) {
        throw "桌面快捷方式未生成: $DesktopPath"
    }
    Write-HermesStep "桌面快捷方式: $DesktopPath"
}
