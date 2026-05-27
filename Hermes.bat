@echo off
setlocal EnableExtensions
cd /d "%~dp0"
title Hermes

echo.
echo ========================================
echo   Hermes
echo ========================================
echo.

where powershell >nul 2>&1
if errorlevel 1 (
  echo [ERROR] PowerShell is required.
  pause
  exit /b 1
)

if not exist "hermes-webui\server.py" (
  echo [ERROR] Missing hermes-webui folder.
  pause
  exit /b 1
)
if not exist "hermes-agent\run_agent.py" (
  echo [ERROR] Missing hermes-agent folder.
  pause
  exit /b 1
)

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\windows\launch.ps1" -FromShortcut
set "HERMES_EXIT=%ERRORLEVEL%"
if not "%HERMES_EXIT%"=="0" (
  echo.
  echo Startup failed. Code: %HERMES_EXIT%
  echo See messages above or logs under %%TEMP%%\hermes-setup-*.log
  pause
)
exit /b %HERMES_EXIT%
