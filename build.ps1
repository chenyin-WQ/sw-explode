<#
.SYNOPSIS
    构建 sw-explode 并收集 SolidWorks interop DLL。

.EXAMPLE
    .\build.ps1
    .\build.ps1 -SwDir "D:\SW\SolidWorks2024\SOLIDWORKS"
#>
[CmdletBinding()]
param(
    [string]$SwDir,
    [string]$OutDir
)

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
if (-not $OutDir) { $OutDir = Join-Path $root 'dist' }

function Find-SolidWorks {
    param([string]$Hint)

    if ($Hint) {
        if (Test-Path (Join-Path $Hint 'SolidWorks.Interop.sldworks.dll')) { return $Hint }
        throw "指定的 -SwDir 里找不到 SolidWorks.Interop.sldworks.dll：$Hint"
    }

    # 1) registry
    foreach ($hive in 'HKLM:\SOFTWARE\SolidWorks', 'HKLM:\SOFTWARE\WOW6432Node\SolidWorks') {
        if (-not (Test-Path $hive)) { continue }
        foreach ($key in Get-ChildItem $hive -ErrorAction SilentlyContinue) {
            foreach ($prop in 'SolidWorks Folder', 'InstallDir', 'Path') {
                $v = (Get-ItemProperty $key.PSPath -ErrorAction SilentlyContinue).$prop
                if ($v -and (Test-Path (Join-Path $v 'SolidWorks.Interop.sldworks.dll'))) { return $v }
            }
        }
    }

    # 2) running process
    $p = Get-Process SLDWORKS -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($p -and $p.Path) {
        $dir = Split-Path $p.Path -Parent
        if (Test-Path (Join-Path $dir 'SolidWorks.Interop.sldworks.dll')) { return $dir }
    }

    # 3) common install roots
    $candidates = @()
    foreach ($drive in (Get-PSDrive -PSProvider FileSystem).Name) {
        $candidates += "${drive}:\Program Files\SOLIDWORKS Corp\SOLIDWORKS"
        $candidates += "${drive}:\Program Files\SolidWorks Corp\SolidWorks"
        $candidates += "${drive}:\SW\SolidWorks2024\SOLIDWORKS"
        $candidates += "${drive}:\SW\SolidWorks2023\SOLIDWORKS"
    }
    foreach ($c in $candidates) {
        if (Test-Path (Join-Path $c 'SolidWorks.Interop.sldworks.dll')) { return $c }
    }

    throw "找不到 SolidWorks 安装目录。请用 -SwDir 指定（含 SolidWorks.Interop.sldworks.dll 的目录）。"
}

function Find-Csc {
    $candidates = @(
        "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe",
        "$env:WINDIR\Microsoft.NET\Framework\v4.0.30319\csc.exe"
    )
    foreach ($c in $candidates) { if (Test-Path $c) { return $c } }
    throw "找不到 csc.exe（.NET Framework 4.x 编译器）。安装 .NET Framework 4.8 后重试。"
}

$swDir = Find-SolidWorks -Hint $SwDir
$csc   = Find-Csc
Write-Host "SolidWorks : $swDir"
Write-Host "csc        : $csc"

New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

$refs = @(
    'SolidWorks.Interop.sldworks.dll',
    'SolidWorks.Interop.swconst.dll'
)

$cscArgs = @('/nologo', '/optimize+', '/target:exe', "/out:$OutDir\ExplodeTool.exe")
foreach ($r in $refs) { $cscArgs += "/r:$swDir\$r" }
$cscArgs += (Join-Path $root 'src\ExplodeTool.cs')

& $csc @cscArgs
if ($LASTEXITCODE -ne 0) { throw "编译失败（csc exit $LASTEXITCODE）" }

# 三个 DLL 缺一不可：sldworks / swconst 是编译期引用，swcommands 供内部命令枚举使用
foreach ($dll in 'SolidWorks.Interop.sldworks.dll', 'SolidWorks.Interop.swconst.dll', 'SolidWorks.Interop.swcommands.dll') {
    $src = Join-Path $swDir $dll
    if (Test-Path $src) { Copy-Item $src $OutDir -Force; Write-Host " + $dll" }
    else { Write-Warning "缺少 $dll（不是所有版本都带 swcommands）" }
}

Write-Host ""
Write-Host "构建完成：$OutDir" -ForegroundColor Green
Write-Host "用法：打开装配体后双击 run.bat，或 dist\ExplodeTool.exe 0.05"
