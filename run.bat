@echo off
chcp 65001 >nul
setlocal
cd /d "%~dp0"

rem Usage: run.bat [gap-factor]
rem   0.03 tight / 0.05 default / 0.12 wide

set GAP=%~1
if "%GAP%"=="" set GAP=0.08

if not exist "dist\ExplodeTool.exe" (
  echo [x] dist\ExplodeTool.exe not found.
  echo     Run build.ps1 first, or put the released dist folder here.
  pause
  exit /b 1
)

echo.
echo   gap factor = %GAP%   ^(0.03 tight / 0.05 default / 0.12 wide^)
echo   Open the assembly in SOLIDWORKS, click the graphics area, then press any key.
pause >nul

dist\ExplodeTool.exe %GAP%

echo.
echo   Done. Log: dist\explode_log.txt
echo   Back in SOLIDWORKS: right-click the Exploded View feature - Collapse.
timeout /t 5 >nul
