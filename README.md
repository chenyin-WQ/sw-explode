# sw-explode

SOLIDWORKS 装配体**分层爆炸视图**工具集。打开装配体，跑一次，按主轴自动分层、双向阶梯展开，生成一堆**可继续编辑的原生爆炸步骤**（不是截图，不是临时位移）。

![爆炸视图结果](docs/explode-result.png)

> 上面这张是实测输出：谐波齿轮减速器，87 个零部件、主轴自动判定为 X（132 mm）、分出 10 层、生成 9 个爆炸步骤，跨度 573 mm。

---

## 它能做什么

- **一键**：双击 `run.bat`，2 秒出爆炸视图
- **分层而不是乱炸**：按零件包围盒沿主轴聚类，同层零件一起走，层层递进 —— 板、轴、法兰这类堆叠装配出来是整齐的"抽拉式"爆炸，不是四面八方天女散花
- **每层都动**：首层固定在原位当作基准，其余层依次递进，不存在"某一层始终没炸开"的情况
- **原生步骤**：每层是一个 `IExplodeStep`，在 FeatureManager 的「爆炸视图」下可见、可单独改距离/删除，也随配置保存、能出工程图和动画
- **幂等**：重复运行会先清空旧步骤再重建，随便调参数重试

## 环境

| 项 | 要求 |
|---|---|
| SOLIDWORKS | 2018 及以上（`IConfiguration::AddExplodeStep2` 从 2018 起有） |
| 系统 | Windows x64 |
| 运行时 | .NET Framework 4.x（Win10/11 自带） |
| 编译 | 可选，用 `csc.exe`（.NET Framework 自带，无需 VS） |

## 用法

### 方式 A：直接跑 exe（推荐）

1. 用 SOLIDWORKS 打开装配体（文档保持在前台）
2. 双击 `run.bat`
3. 回到 SW 看结果，日志在 `dist/explode_log.txt`

调间距：

```bat
run.bat 0.03    :: 紧凑
run.bat 0.05    :: 默认
run.bat 0.12    :: 很开
```

参数是「层间距 ÷ 主轴长度」，取值 0.02 ~ 0.2 之间比较正常。

### 方式 B：VBA 宏（不想跑外部程序时）

`src/vba/` 里有三个宏，复制内容粘进 SW 的 VBA 编辑器即可：

| 文件 | 作用 |
|---|---|
| `1_ExplodeAuto.bas` | 调 `IAssemblyDoc::AutoExplode()`，SW 自己算间距，最省事但不可控 |
| `2_ExplodeTune.bas` | 批量改已有爆炸步骤的间距：统一成 N mm，或整体按系数缩放 |
| `3_ExplodeSelected.bas` | 自算主轴 + 轴向排序 + 逐件 `AddExplodeStep2`，可控版 |

粘贴步骤：`工具 > 宏 > 新建…`（VBA 类型）→ 把文件内容整段粘进 `Module1` → `F5`。
想长期用：`文件 > 另存为` 存成 `爆炸.swp`，再在 `工具 > 自定义 > 键盘` 里绑个按钮。

> `.bas` 文件在仓库里是 UTF-8 with BOM。如果导入后中文注释乱码，改用"打开文件 → 全选复制 → 粘贴进模块"的方式，不要用「导入文件」。

### 撤销

- **回到装配状态**：右键 FeatureManager 里的「爆炸视图」→ 解除爆炸（步骤还在，随时能再展开）
- **彻底删掉**：Ctrl+Z，或右键爆炸视图特征 → 删除

## 构建

```powershell
.\build.ps1                       # 自动探测 SolidWorks 安装目录
.\build.ps1 -SwDir "D:\SW\SolidWorks2024\SOLIDWORKS"
```

如果提示 `AuthorizationManager 检查失败`（Windows 默认执行策略是 Restricted），这样跑：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\build.ps1
```

`build.ps1` 做两件事：

1. 用 `csc.exe` 把 `src/ExplodeTool.cs` 编成 `dist/ExplodeTool.exe`
2. 从你的 SolidWorks 安装目录复制三个 interop DLL 到 `dist/`

**仓库里不放 SolidWorks 的 interop DLL**（那是 Dassault 的发行文件），必须由构建脚本从本机 SW 安装目录取。这也就是"缺了 DLL 会静默失败"的原因 —— 早期版本我在这上面栽了很久。

## 实现要点

```
读 87 个组件包围盒  →  算整体 bbox，方差最大的轴 = 主轴
        ↓
按主轴坐标排序，间距 < 4.5% 轴长的归为同一层
        ↓
第 0 层不动，其余层按层号递进：位移 = gap × 层号   （单向阶梯，保证每层都离开原位）
        ↓
每层：清选择 → SelectData.Mark = 1 → 逐个 Select4 → AddExplodeStep2(位移, 轴, 反向, …)
        ↓
ShowExploded(true) + 等轴测 + 缩放全屏
```

源码就一个文件 `src/ExplodeTool.cs`，280 行左右，逻辑全在里面。

## 踩过的坑（2024 SP5 实测）

这几条是拿真机撞出来的，网上的示例基本都不提：

| 现象 | 真正原因 |
|---|---|
| `AddExplodeStep2` 一直返回 `null`，`err = 3` | **选择集必须带 `Mark = 1`**。用 `Select4(true, null, false)`（不带 SelectData）选中的组件，SW 认为"没有可用组件"，返回 `swCreateExplodeStepError_NoComponents`。必须 `sm.CreateSelectData()` 后设 `sd.Mark = 1` 再 `Select4(true, sd, false)` |
| `err = 5` | `swCreateExplodeStepError_OpenExplodePMP` —— 爆炸 PropertyManager 还开着。调用前必须 ESC 关掉面板 |
| VBS/JS 里调 `AddExplodeStep2` 报 `类型不匹配 (0x80020005)` | **SolidWorks 的 IDispatch 暴露不完整**，`AddExplodeStep2` / `AddRadialExplodeStep` 只能走 vtable 早绑定。VBScript、JScript、PowerShell 的 late binding 全部无效 —— 必须用 C#/VB.NET 编译成 exe（或 SW 内置 VBA） |
| C# 里 `Marshal.GetActiveObject("SldWorks.Application")` 崩溃 / `TYPE_E_ELEMENTNOTFOUND` | 改用 `Activator.CreateInstance(Type.GetTypeFromProgID("SldWorks.Application"))`。SolidWorks 是单实例 COM 服务器，这样拿到的是**已经打开的那个实例**，不会新起进程 |
| 编译好的 exe 运行直接崩，没有异常信息 | interop DLL 不在 exe 同目录。见上面「构建」 |
| `IComponent2::IsSuppressed()` 对所有零件都返回 `True` | 2024 SP5 上的行为差异，别用它过滤零件，会一个都剩不下 |
| `IExplodeStep::ExplodeDistance` 写入后读回还是 0 | late binding 下属性写入无效；早绑定下可写，但 `AutoSpaceComponentsOnDrag = True` 的步骤仍以自动间距为准 |

`IAssemblyDoc::AutoExplode()` 也能一键，但实测在 2024 SP5 上**时灵时不灵**（同样调用序列，有时生成 1 个含 86 组件的步骤，有时什么都不做），且出的图间距按"每个零件独立阶梯"算，87 个零件能炸出 2.5 米跨度。所以本工具走自算分层的路线。

## 目录

```
sw-explode/
├─ src/
│  ├─ ExplodeTool.cs          主程序（C#，早绑定）
│  └─ vba/                    三个 VBA 宏
├─ docs/
│  └─ explode-result.png      实测效果
├─ build.ps1                  编译 + 收集 DLL
├─ run.bat                    双击运行
└─ dist/                      构建产物（.gitignore）
```

## License

MIT
