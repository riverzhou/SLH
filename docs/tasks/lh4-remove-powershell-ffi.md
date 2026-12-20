# LH-4 编程助手长程任务卡：移除 bash/run_check 的 PowerShell helper

> 状态：**已完成（2026-12-20）**。用户在 LH-3 后明确选择「方案 A」：
> 允许 adapters 在窄范围内用 Dart FFI 直接调用 Win32 Job Object，
> 并把 PowerShell 从 `bash`/`run_check` 执行路径彻底移除。

## 1. 可验收目标

1. **LH-4.1 ADR 与架构窄例外**：写 ADR 0007；`slh_adapters` 新增
   `ffi ^2.2.0` 直接依赖（同版本已在 lock/第三方声明中，无新包）；只有
   `packages/slh_adapters/lib/src/platform/**` 可导入 `dart:ffi`/`package:ffi`
   （`win32` 包仍只 app DPAPI 使用）；checker、架构/AGENTS/README 同步。
2. **LH-4.2 直接 FFI Job Object runner**：新增 `Win32Job` 窄绑定（CreateJobObject /
   SetInformationJobObject KILL_ON_JOB_CLOSE / AssignProcessToJobObject /
   TerminateJobObject / CloseHandle）；Windows bash 通过 stdin gate 先阻塞、Dart
   在无子进程时 assign 到 job、再放行脚本（`exec bash <script>`）；超时
   TerminateJobObject、正常退出/异常 finally close job；彻底删除 `_bashJobWaitWrapper`
   以外的 PowerShell helper 脚本与 `-EncodedCommand` 调用；`run_check` 复用同一 runner。
3. **LH-4.3 回归与收尾**：既有 bash 超时/延迟写标记、run_check Node 挂起超时回归全过；
   正常 echo/exit/cwd/引号/换行/大输出/spill 回归全过；无令 bash 路径出现
   PowerShell；测量 helper 开销下降；无新增常驻 token；全量质量门、文档、逐项本地
   commit、工作树干净。

## 2. 边界

- 只替换 `bash`/`run_check` 的 Windows Job Object 机制；不改变命令语义、权限/
  审批/预算默认值，不引入新的外部 package（`ffi 2.2.0` 已在 lock 和 notices）。
- 不做 C4 输入自动化/截图/子代理/插件/LSP/worktree；不改桌面观察工具里既有的
  PowerShell 查询（那是独立路径，另行评估）。
- Windows 限定；macOS/Linux 保持直接 signal（不声称有树终止）。若 FFI/Job
  Object 在 32 位布局/非 Windows 上不适用，明确 error 或保留旧路径。
- 不 push/tag/改历史；需要用户决策或连续失败则停下记录。

## 3. 里程碑与验收

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-4.1 | ADR 0007 + 窄 FFI 规则 + checker | ADR/architecture/AGENTS/README 写明唯一例外；checker 对 platform 外的 `dart:ffi`/`package:ffi`/`package:win32` 报违规（临时探针验证后移除）；`ffi` 直接依赖进入 adapters pubspec/lock；无新第三方包 | **已完成**（quality §4.31，161 测试） |
| LH-4.2 | `Win32Job` FFI + gate runner | 64-bit struct size 校验；gate→assign→放行→超时 terminate→等待退出≤2s→关闭 job→管道关闭≤3s；真实 `sleep`/npm hang 超时回归通过、无晚到输出/残留；成功/失败/引号/换行/cwd/spill 回归通过；源码中 bash runner 不再调用 PowerShell | **已完成**（quality §4.31） |
| LH-4.3 | 收尾 | 全量 format/analyze/architecture/tests/Windows Release；quality §4.31；README/AGENTS/roadmap 同步；本地 commits；工作树干净；开销实测 | **已完成** |

## 4. 回滚

每个里程碑独立本地 commit；回退该 commit 可恢复旧 helper 或 LH-3 行为。无持久
状态迁移、无 prompt/工具 schema 改动。ADR 0007 记录被拒方案（纯 bash/MSYS、
taskkill、PowerShell helper）。

## 5. 批次之后（仅登记）

桌面观察工具的 PowerShell 查询是否改 FFI/系统 API 单独评估；C4 受控输入 ADR
与确认；LSP/worktree/子代理/插件仍待确认。
