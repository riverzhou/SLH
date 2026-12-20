# LH-5 编程助手长程任务卡：彻底清除 PowerShell 调用

> 状态：**已完成（2026-12-20）**。用户要求「彻彻底底把 PowerShell 的调用清理干净」。
> LH-4 已清除 `bash`/`run_check` 的 helper；本批清理剩余 runtime 与测试调用。

## 1. 可验收目标

1. **LH-5.1 桌面观察去 PowerShell**：把 `observation_tools.dart` 的两个 Windows
   观察工具改用 ADR 0007 授权目录中的 Dart FFI：
   - `desktop_list_windows`：`EnumWindows` + `IsWindowVisible` + `GetWindowTextW`
     + `GetWindowThreadProcessId` + `OpenProcess/QueryFullProcessImageNameW`
     （保持 `- hwnd N · pid P · process · title` 格式、≤80 行、有界字符、排序稳定）；
   - `desktop_accessibility_tree`：直接 COM `IUIAutomation`（`CoCreateInstance`
     CLSID_CUIAutomation / IID_IUIAutomation → ElementFromHandle →
     ControlViewWalker → 只读 Current 属性；不调用 pattern、不激活/输入/截图），
     保留 hwnd/top-level 校验、depth/node/chars 限制与“Truncated”注记；
     COM 对象全部 Release、失败 HRESULT 明确 error。
   删除 `_axTreeScript`、`_utf16LeBase64` 等 PowerShell 代码。
2. **LH-5.2 测试也不调用 PowerShell**：把 observation 的真实窗口 smoke 从
   PowerShell WinForms 探针改为纯 Dart(dart:ffi) 子进程窗口 helper（或等价无
   PowerShell 方法）；删除测试里的 `powershell.exe`/`_encodePowerShell`/
   `_probeWindowScript`；所有既有断言保持通过。
3. **LH-5.3 收尾**：全仓库审计没有可执行的 PowerShell 调用（搜索只剩历史记录或
   “禁止回退 cmd/PowerShell/WSL”的说明）；全量质量门、文档、本地 commit。

## 2. 边界

- 只改 Windows 桌面只读观察实现与对应测试；UI 不变，工具 schema/描述/上限/
  提示资产不变（应零新增 token、零 prompt 版本变化）。
- 仍是只读：只枚举窗口 / 读 UIA 元素属性与遍历；无输入、无激活、无截图、无
  文件写；不引入新依赖（继续用 ADR 0007 的 dart:ffi/package:ffi 例外）。
- 不改 bash/run_check 的 LH-4 实现，不做 C4 受控输入/子代理/LSP/插件。
- 不 push/tag；遇到需决策/连续失败则记录并停下。

## 3. 里程碑验收

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-5.1 | FFI 窗口枚举 + UIA 树 | 真实本机窗口列表有 hwnd/pid/进程/标题；UIA 树（临时 Win32 探针窗口）能读到窗口标题/标签/按钮名称并正确截断；坏 hwnd 拒绝；无 PowerShell 调用；COM 失败有明确错误 | **已完成**（quality §4.32，161 测试） |
| LH-5.2 | 无 PowerShell 的真实窗口测试 | 测试用纯 Dart FFI 创建并销毁临时顶层窗口；`desktop_list_windows` 能找到 hwnd/title，`desktop_accessibility_tree` 读控件名称；测试文件不含 `powershell` 可执行调用 | **已完成** |
| LH-5.3 | 收尾 | `grep -rI powershell` 审计只余历史/禁用说明；全量 tests/format/analyze/architecture/Windows Release；quality §4.32；README/AGENTS/roadmap/ADR 0007 同步；本地 commits；工作树干净 | **已完成** |

## 4. 回滚与后续

每个里程碑本地 commit，可单独 revert；无持久状态/提示/协议变化。后续同样
PowerShell 其实不在项目调用中即可保持；C4 输入自动化等仍按 roadmap 确认门。

## 5. 交付结果（2026-12-20）

- 本地 commit（未 push/tag）：`ced1c5d` — `refactor: replace observation
  PowerShell calls with Dart FFI`；本收尾文档见所在提交。
- 新增 `packages/slh_adapters/lib/src/platform/win32_desktop.dart`（ADR 0007
  窄 FFI 目录）：`EnumWindows`/`IsWindowVisible`/`GetWindowTextW`/
  `GetWindowThreadProcessId`/`OpenProcess`/`QueryFullProcessImageNameW` 实现
  `listWin32Windows()`；COM `IUIAutomation`（CoCreateInstance →
  get_ControlViewWalker → ElementFromHandle → ControlView 子/兄弟遍历 + 只读
  Current 属性）实现 `readWin32UiaTree()`；HRESULT 错误带十六进制码、COM 对象
  全部 Release、`out` 空指针按 `address == 0` 检查。`desktop_list_windows`
  保留原行格式、≤80 行、12000 字符截断；`desktop_accessibility_tree` 保留顶层
  可见窗口校验、depth/node/chars 边界与 Truncated 注记，并在独立 isolate 中
  读取、20s 超时（kill isolate 并如实报错）。
- `observation_tools.dart` 删除 `_axTreeScript`、`_utf16LeBase64`、
  `powershell.exe` 调用；新增纯 Dart FFI fixture
  `test/fixtures/win32_probe_window.dart`（CreateWindowExW 的 STATIC/BUTTON
  窗口 + GetMessageW 循环），observation 测试用
  `Platform.resolvedExecutable --packages=… fixture title` 启动它并读取 hwnd；
  测试里的 `_encodePowerShell`/`_probeWindowScript` 已删除；tearDown 对 Windows
  临时目录 sharing 错误做 10×100ms 重试。
- 审计：`grep -rIn "powershell\|PowerShell\|pwsh" --include="*.dart"
  --include="*.yaml" --include="*.json" packages apps tool` 仅剩 2 处
  “不回退 cmd/PowerShell/WSL”的说明字符串与 fixture 注释 “PowerShell-free”；
  无 `powershell.exe`/`pwsh` 触发点、无 `.ps1` 文件。
- 验证：**161 测试通过**（domain 38、contracts 2、adapters 77、UI 26、app 18；
  observation 真实窗口 smoke 仍通过：list 找到 hwnd/title；tree 读到
  `Read-only accessibility probe label`、`Probe action`(Button)、`Probe group`、
  `Nested probe text`，depth=0 / nodes=1 截断、坏 hwnd 拒绝）；格式 99 文件 0
  待改、架构 59 文件 0 违规、`flutter analyze` 无问题、`flutter build windows`
  Release 成功；无模型调用（0 tokens）。`desktop_list_windows` 本机 3 次
  0–8ms（纯 Dart FFI，不再启动子进程）。
- 限制：仅 Windows 11 实测；UIA 只读 Control View（不调用 pattern）；20s 是
  等待 isolate 的上限，不保证能强杀卡死的 native COM 线程（调用者仍按时得到
  错误、无 partial tree）；fixture 窗口在测试期间短暂可见、tearDown 关闭；
  macOS/Linux 仍 unavailable。无 prompt/tool schema/参数/上限/提示资产变化，
  零新增 token，无新依赖。未做 C4 受控输入等后续门。
