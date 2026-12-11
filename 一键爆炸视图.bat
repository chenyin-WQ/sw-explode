@echo off
chcp 936 >nul
setlocal
cd /d "%~dp0"

set GAP=%~1
if "%GAP%"=="" set GAP=0.05

if not exist "dist\ExplodeTool.exe" (
  echo [x] 没找到 dist\ExplodeTool.exe
  echo     先在 SOLIDWORKS 里打开装配体，再双击「重新编译(版本不对时用).bat」
  pause
  exit /b 1
)

echo.
echo   间距系数 = %GAP%   ^(0.03 紧凑 / 0.05 默认 / 0.12 很开^)
echo.
echo   请确认：SOLIDWORKS 已经打开装配体，并且点过一下图形区。
echo   准备好后按任意键执行...
pause >nul

dist\ExplodeTool.exe %GAP%

echo.
echo   完成。日志在 dist\explode_log.txt
echo   回到 SOLIDWORKS 查看；要回到装配状态就右键「爆炸视图」- 解除爆炸。
echo.
timeout /t 6 >nul