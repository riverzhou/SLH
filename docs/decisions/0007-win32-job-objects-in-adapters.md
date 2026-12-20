# ADR 0007: adapters 的窄 FFI 例外 — Windows Job Object 进程树收尾

状态：已采纳（2026-12-20；用户明确选择「方案 A」，要求移除 PowerShell helper）。

## 背景

LH-3 修复统一 `bash`/`run_check` 的超时收尾时发现：Windows 上只 kill 直接
子进程不够，`sleep` 或 `npm` 拉起的原生 `cmd.exe/node.exe` 会继续运行并持有
stdout/stderr 管道，1 秒超时实测拖到 8 秒且读到晚到输出。实测 `taskkill /T /F`
与 MSYS 进程组 `kill` 都各有漏网后代；能覆盖原生后代的可靠机制是 Win32
Job Object（`KILL_ON_JOB_CLOSE`）。LH-3 曾借一次性 PowerShell helper 作为
Job Object 的 FFI 宿主，虽然测试通过，但引入 PowerShell 启动开销（每次约
0.2s）且用户明确反对在工具路径中出现 PowerShell。

## 决策

- 允许 `slh_adapters` 在**唯一窄目录** `lib/src/platform/` 下导入
  `dart:ffi` / `package:ffi`，直接调用 Win32 Job Object API：
  `CreateJobObjectW`、`SetInformationJobObject`（ExtendedLimitInformation，
  `LimitFlags=0x2000` KILL_ON_JOB_CLOSE）、`AssignProcessToJobObject`、
  `TerminateJobObject`、`OpenProcess`、`CloseHandle`。当前文件为 `win32_job.dart`（Job Object）与 `win32_desktop.dart`
  （只读窗口枚举/UIA，LH-5 加入）；不把它们导出到 `slh_adapters` 公共入口，不泄漏 Win32 类型。
- `packages/slh_adapters/pubspec.yaml` 增加精确兼容的直接依赖 `ffi: ^2.2.0`
  （同版本已经由 app 使用并在 `pubspec.lock` / `docs/third-party-notices.md` 中，
  BSD-3-Clause；不引入新包）。`win32` 包仍只允许 app 的 DPAPI adapter 使用。
- `tool/check_architecture.dart` 增加窄规则：`slh_adapters` 中只有
  `lib/src/platform/` 可以导入 `dart:ffi`/`package:ffi`；`package:win32` 在
  adapters 中一律禁止。其它 adapter 文件、UI、domain 仍禁止 FFI。
- 启动握手防止竞态：Windows 上先以 `bash -c <gate>` 启动一个只读 stdin 的
  gate（不产生子进程）→ Dart 把该 bash 进程加入 job → 写一行 stdin 放行 →
  gate `exec` 真正脚本；这样所有用户进程与后代都在 job 内。
  超时调用 `TerminateJobObject`（失败才回退直接 kill）；根 bash 退出或异常时
  在 `finally` 关闭 job handle，`KILL_ON_JOB_CLOSE` 清掉遗留后代，使管道关闭
  有界。64 位结构布局在创建时校验（期望 144 字节）；非 Windows 保持直接 signal。
- PowerShell helper 脚本、`-EncodedCommand` 与就绪文件协议全部从
  `workspace_read_only_tools.dart` 删除；`bash`/`run_check` 的 Windows 路径不再
  启动 PowerShell。桌面观察工具（`desktop_list_windows` 等）的 PowerShell
  查询是独立路径，不在本 ADR 范围。

## 被拒备选

1. **纯 bash/MSYS 进程组 kill**：能杀 `/usr/bin/sleep`，但对 `npm run test` 的
   Windows 原生 `cmd.exe/node.exe` 无效，不能保证超时真的停止。
2. **`taskkill /T /F`**：返回成功但会漏掉部分已重挂的后代，仍留管道与残留。
3. **PowerShell Job Object helper**：功能可用但每次启动约 0.2s、依赖用户反感
   的 PowerShell；用户明确要求移除。
4. **把 Job 逻辑放进 app composition root**：CLI 与 adapter 单测没有 composition
   root，需要额外公共接缝；而窄 FFI 例外更小、更直接。

## 后果与回滚

- 无新外部包；adapters 增加 `ffi` 直接依赖声明；架构文档、AGENTS、README 与
  checker 同步此唯一例外。
- Windows runner 增加 native `Win32Job`；16 位/32 位布局不支持时明确失败；仅
  Windows 64 位实测，macOS/Linux 行为不变（仍是直接 signal）。
- 回归：既有真实 `sleep` 超时测试、Node/npm 挂起 `run_check` 超时测试、echo/
  引号/换行/cwd/spill/全量测试与 Windows Release。开销从 LH-3 实测
  185–210ms 降到约 76–125ms（echo 本机探针，非基准）。
- 回滚：回退 LH-4 的 commit 会恢复 LH-3 PowerShell helper 行为；若同时不接受
  helper，可退回直接 signal 并接受无法清理原生后代/管道可能拖长的限制。

## 2026-12-20 LH-5 扩展（同一窄例外）

用户要求彻底清理所有 PowerShell 调用后，同目录新增 `win32_desktop.dart`：
只读 `EnumWindows`/窗口文本/进程名（替换 `desktop_list_windows` 的 PowerShell）
与 COM `IUIAutomation` ControlView 只读树（替换 `desktop_accessibility_tree` 的
PowerShell UI Automation）；observation 测试的 PowerShell WinForms 探针也改为
纯 Dart FFI 临时窗口 fixture。范围仍是 `lib/src/platform/` 窄 FFI 例外；无新
依赖、无 prompt/tool schema 变化；`win32` 包仍只 app 使用。
