@echo off
chcp 936 >nul
setlocal
cd /d "%~dp0"

echo ============================================================
echo   用你本机的 SOLIDWORKS 版本重新编译 ExplodeTool
echo   （包里带的 interop DLL 是 SW2024 的，版本不对就跑这个）
echo ============================================================
echo.

if exist "dist\ExplodeTool.exe" (
  if not exist "dist\_backup" mkdir "dist\_backup" >nul 2>&1
  copy /y "dist\ExplodeTool.exe" "dist\_backup\ExplodeTool.exe" >nul 2>&1
)

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0build.ps1"

echo.
if exist "dist\ExplodeTool.exe" (
  echo   [OK] 编译完成，现在可以双击「一键爆炸视图.bat」了。
) else (
  echo   [X] 编译失败。看上面的报错；多半是没找到 SOLIDWORKS 安装目录。
  echo       手动指定：
  echo       powershell -NoProfile -ExecutionPolicy Bypass -File build.ps1 -SwDir "D:\你的路径\SOLIDWORKS"
)
echo.
pause