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
echo   正在处理，请稍等十几秒，不要关这个窗口...
echo.

del /q "dist\explode_log.txt" >nul 2>&1
dist\ExplodeTool.exe %GAP%
set RC=%ERRORLEVEL%

echo.
echo   ---------- 运行结果 ----------
if exist "dist\explode_log.txt" (
  type "dist\explode_log.txt"
) else (
  echo   没有生成日志文件，说明程序没跑起来。
  echo   请双击「重新编译(版本不对时用).bat」用你本机的 SOLIDWORKS 版本重编一次。
)
echo   ------------------------------
echo   退出码 = %RC%
echo.
echo   回到 SOLIDWORKS 查看。要回装配状态：右键「爆炸视图」- 解除爆炸。
echo.
pause
