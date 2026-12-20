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

## 6. 交付结果（2026-12-20）

- 本地 commit（未 push/tag）：`765a5eb` — `refactor: replace PowerShell bash
  helper with Win32 Job Object FFI`；本收尾文档见所在提交。
- 新增 `packages/slh_adapters/lib/src/platform/win32_job.dart`：adapters 唯一 FFI
  文件，直接调用 `CreateJobObjectW` / `SetInformationJobObject`
  （KILL_ON_JOB_CLOSE=0x2000）/ `AssignProcessToJobObject` /
  `TerminateJobObject` / `OpenProcess` / `CloseHandle`；64 位结构布局校验
  144 字节；不导出公共 API。`packages/slh_adapters/pubspec.yaml` 增加
  `ffi: ^2.2.0` 直接依赖（同版本已在 lock/notices，无新包）。
- Windows runner：bash 以 stdin gate 启动（尚未产生子进程）→
  `Win32Job.assignProcess(process.pid)` → 写 `go\n` 关闭 stdin 放行 →
  gate `exec bash <临时 .sh 脚本>`；超时 `TerminateJobObject`（失败回退直接
  kill）；根退出/异常 `closeJob()` 触发 KILL_ON_JOB_CLOSE 清理全部后代；等待
  退出≤2s、管道关闭≤3s。旧 PowerShell helper 脚本、EncodedCommand、ready 文件
  协议全部从 `workspace_read_only_tools.dart` 删除（该文件只剩
  “不回退 cmd/PowerShell”的提示文字）。`run_check` 复用同一 runner/证据字段。
- 架构：`tool/check_architecture.dart` 新规则——adapters 只有
  `lib/src/platform/` 可用 `dart:ffi`/`package:ffi`，`package:win32` 在 adapters
  禁止；临时探针实测违规被拒并已删除。ADR 0007、architecture、AGENTS、README、
  roadmap、quality §4.31 同步；§4.30 标注 PowerShell helper 已被取代。
- 验证：**161 测试通过**（domain 38、contracts 2、adapters 77、UI 26、app 18；
  新增 `win32_job_test.dart` 1 个）；格式 97 文件 0 待改、架构 58 文件 0 违规、
  analyze 无问题、Windows Release 成功；无模型调用（0 tokens）。
- 成本实测（Windows 本机探针）：echo 125/76/103ms（LH-3 为 185–210ms）；
  `timeoutMs=1000` 的 `sleep 8` 探针 1042ms（LH-3 1202ms，修复前 8059ms），
  无晚到输出；既有真实 `sleep` 超时与 Node/npm 挂起 `run_check` 超时回归全过，
  无 hang 残留、无 `slh_bash_cmd_*` 临时文件残留。
- 未验证/限制：仅 64 位 Windows + Git Bash 实测；非 Windows 仍直接 signal；
  桌面观察工具的 PowerShell 查询是独立路径未改；无后台 job；helper 脚本文件
  运行期间含命令文本、finally 删除；无外部 CancelToken 路径。
