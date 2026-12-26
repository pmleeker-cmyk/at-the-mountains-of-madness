@echo off
setlocal enabledelayedexpansion

REM Auto-updating launcher for At the Mountains of Madness (Windows).
REM Pulls the latest main branch from GitHub, then launches the game in Godot 4.8.

set "SCRIPT_DIR=%~dp0"
for %%I in ("%SCRIPT_DIR%..") do set "REPO_DIR=%%~fI"
cd /d "%REPO_DIR%"

where git >nul 2>&1
if %errorlevel%==0 (
  for /f "delims=" %%B in ('git rev-parse --abbrev-ref HEAD 2^>nul') do set "BRANCH=%%B"
  if /i "!BRANCH!"=="main" (
    git pull --ff-only origin main >nul 2>&1
  )
)

set "GODOT_EXEC="
if defined GODOT_BIN if exist "%GODOT_BIN%" set "GODOT_EXEC=%GODOT_BIN%"
if not defined GODOT_EXEC (
  for %%G in (godot.exe godot4.exe Godot_v4.8-stable_win64.exe) do (
    for /f "delims=" %%P in ('where %%G 2^>nul') do (
      if not defined GODOT_EXEC set "GODOT_EXEC=%%P"
    )
  )
)

if not defined GODOT_EXEC (
  echo Error: Godot 4.8 was not found on PATH. Install Godot 4.8 or set GODOT_BIN.
  pause
  exit /b 1
)

"%GODOT_EXEC%" --headless --path "%REPO_DIR%" --import --quit >nul 2>&1
start "" "%GODOT_EXEC%" --path "%REPO_DIR%"
