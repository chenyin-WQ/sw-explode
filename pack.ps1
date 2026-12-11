<#
.SYNOPSIS
    打一个可以发给别人的分发包（zip）。

.DESCRIPTION
    1. 跑 build.ps1 确保 dist 是最新的
    2. 收集 exe + interop DLL + 说明 + 启动脚本 + 源码 + 宏
    3. 压成 sw-explode-分享版.zip 放在仓库根目录

    压缩前会把 bat 重新编码成 GBK（cmd 默认代码页），避免中文提示乱码；
    仓库里的原件保持 UTF-8，两边不冲突。

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File .\pack.ps1
#>
[CmdletBinding()]
param(
    [string]$Version = '1.0.0'
)

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$outZip = Join-Path $root "sw-explode-分享版.zip"

Write-Host '[1/4] 构建' -ForegroundColor Cyan
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root 'build.ps1')
if ($LASTEXITCODE -ne 0) { throw '构建失败' }

Write-Host '[2/4] 收集文件' -ForegroundColor Cyan
$stage = Join-Path ([IO.Path]::GetTempPath()) ('swpack_' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$pkg = Join-Path $stage 'sw-explode'
New-Item -ItemType Directory -Force -Path $pkg | Out-Null

Copy-Item (Join-Path $root 'dist') $pkg -Recurse -Force
Copy-Item (Join-Path $root 'src') $pkg -Recurse -Force
Copy-Item (Join-Path $root 'docs') $pkg -Recurse -Force
foreach ($f in 'build.ps1', 'pack.ps1', 'LICENSE', 'README.md', '使用说明.md', 'run.bat') {
    Copy-Item (Join-Path $root $f) $pkg -Force
}
New-Item -ItemType Directory -Force (Join-Path $pkg 'vba') | Out-Null
Copy-Item (Join-Path $root 'src\vba\*.bas') (Join-Path $pkg 'vba') -Force

# 不带运行产物
Remove-Item (Join-Path $pkg 'dist\explode_log.txt') -Force -ErrorAction SilentlyContinue
Remove-Item (Join-Path $pkg 'dist\_backup') -Recurse -Force -ErrorAction SilentlyContinue

# bat 转 GBK（cmd 按 ANSI 代码页读文件，UTF-8 的中文提示会乱码）
$gbk = [Text.Encoding]::GetEncoding(936)
foreach ($bat in '一键爆炸视图.bat', '重新编译(版本不对时用).bat') {
    $p = Join-Path $root $bat
    if (-not (Test-Path $p)) { continue }
    $txt = [IO.File]::ReadAllText($p, [Text.Encoding]::UTF8) -replace "`r`n", "`n" -replace "`n", "`r`n"
    [IO.File]::WriteAllText((Join-Path $pkg $bat), $txt, $gbk)
}

Write-Host '[3/4] 压缩' -ForegroundColor Cyan
if (Test-Path $outZip) { Remove-Item $outZip -Force }
Compress-Archive -Path $pkg -DestinationPath $outZip -CompressionLevel Optimal

Write-Host '[4/4] 检查' -ForegroundColor Cyan
Add-Type -AssemblyName System.IO.Compression.FileSystem
$z = [IO.Compression.ZipFile]::OpenRead($outZip)
$entries = $z.Entries
$z.Dispose()

foreach ($must in 'sw-explode\一键爆炸视图.bat', 'sw-explode\dist\ExplodeTool.exe', 'sw-explode\使用说明.md') {
    if (-not ($entries | Where-Object { $_.FullName -eq $must })) { throw "包内缺少 $must" }
}

$mb = [math]::Round((Get-Item $outZip).Length / 1MB, 2)
Remove-Item $stage -Recurse -Force -ErrorAction SilentlyContinue

Write-Host ''
Write-Host ("完成：{0}  ({1} MB, {2} 个文件)" -f $outZip, $mb, $entries.Count) -ForegroundColor Green
Write-Host '发给同学：整个 zip 发过去，他解压后双击「一键爆炸视图.bat」'
