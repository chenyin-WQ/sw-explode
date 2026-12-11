@echo off
chcp 65001 >nul
setlocal
cd /d "%~dp0"

set GAP=%~1
if "%GAP%"=="" set GAP=0.05

if not exist "dist\ExplodeTool.exe" (
  echo [x] 没有找到 dist\ExplodeTool.exe
  echo     先运行 build.ps1 构建，或把我发布的 dist 目录放到这里。
  pause
  exit /b 1
)

echo.
echo   间距系数 = %GAP%   ^(0.03 紧凑 / 0.05 默认 / 0.12 很开^)
echo   请先在 SOLIDWORKS 里打开装配体并点一下图形区，然后按任意键执行...
pause >nul

dist\ExplodeTool.exe %GAP%

echo.
echo   完成。日志: dist\explode_log.txt
echo   回到 SOLIDWORKS 查看；要回装配状态就右键「爆炸视图」- 解除爆炸。
timeout /t 5 >nul
