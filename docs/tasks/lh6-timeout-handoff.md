# LH-6 编程助手长程任务卡：超时先转后台，由 agent 决定等待或终止

> 状态：**已完成（2026-12-20）**。用户指出：主流做法是超时后先转后台，让前台
> agent 看情况，再决定继续等还是杀掉，而不是到点直接杀。

## 1. 可验收目标

1. **LH-6.1 超时握手**：`bash` 到达 `timeoutMs` 时不再终止命令树；把仍在运行的
   命令保留为**内存中的后台 job**（`bash_1` 等），返回明确的状态、job id、
   已观察输出摘要与下一步提示；`isError` 不把“仍在运行”说成失败。job 继续
   捕获 stdout/stderr，退出后记录 exit code；job 句柄保留，`KILL_ON_JOB_CLOSE`
   只在显式 kill、正常根退出时的遗留清理或进程关闭时生效。
2. **LH-6.2 检查/等待/终止工具**：新增 `bash_job`（仅 edit 工具面）：
   `list` / `status` / `wait`（`wait_ms` 有界）/ `kill`。`status` 返回 state
   （running/completed/killed 等）、耗时、退出码（如已知）、命令摘要、有界输出
   尾；`wait` 等到完成或 `wait_ms` 上限；`kill` 是唯一主动终止入口（TerminateJob
   Object / 回退 direct kill）；未知 job id 明确 error；completed job 仍可查看，
   有界保留并清理最旧 completed 记录。
3. **LH-6.3 `run_check` 同样不盲杀**：超时交回 background job id，不误报 PASS/FAIL；
   证据 JSON 标 `status: 'backgrounded'`（`passed: null`、`timed_out: true`、
   `background_job_id`）；文本说明用 `bash_job` 查看/等待/终止；不再自动重试。
4. **LH-6.4 收尾**：回归测试（超时→后台→查看→等待完成；超时→后台→kill；
   run_check 超时握手；正常前台回归）；文档/quality §4.33；checker/全量门；
   本地 commit；工作树干净。不改 prompt 资产；工具描述/schema 承担指引（bash_job
   新增约 1.16k 源码字符 + bash 描述增加约 263 字符；不是零 token，见 quality §4.33）。

## 2. 边界

- 仅当前进程/当前 workspace 工具实例的内存 job；不持久化、不跨重启恢复、不
  重新执行命令；不改 bash/run_check 的权限/审批/预算政策。
- 保留有界输出（job 状态查询结果有字符上限）；不新增外部依赖。
- 不做 C4 受控输入/子代理/插件；不改 `bash` 成功/失败/exit code/cwd/spill
  既有语义（仅在超时分支改变为 handoff）。
- 不做自动 TTL kill；未处理的后台 job 由显式 kill 或进程退出时 Job Object
  句柄关闭清理（文档写明，避免“到点又偷偷杀”）。
- 不 push/tag；需决策/连续失败记录并停下。

## 3. 里程碑与验收

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-6.1 | `bash` 超时 handoff + job 状态机 | 1s 超时的 `sleep 2; echo after` 返回 background job id；之后 `bash_job wait` 可看到 after 与 exit 0；超时后进程/输出仍活；正常前台命令语义不变；无 direct kill | **已完成**（quality §4.33，163 测试） |
| LH-6.2 | `bash_job` list/status/wait/kill | `status` 在 running 时显示部分输出与耗时；`wait` 到完成或超时；`kill` 终止真实进程树且之后状态明确；list 有界；未知 id error；readonly 模式不暴露；edit/CLI 工具面包含它 | **已完成** |
| LH-6.3 | `run_check` timeout handoff | Node/npm hang 超时后返回 background job id，不标 PASS/FAIL；证据 status/字段正确；用 `bash_job kill` 收尾无残留；正常 PASS/FAIL/retry 回归不变 | **已完成** |
| LH-6.4 | 收尾 | 全量 format/analyze/architecture/tests/Windows Release；quality §4.33；README/AGENTS/roadmap 同步；本地 commits；工作树干净 | **已完成** |

## 4. 回滚与后续

每个里程碑本地 commit，可单独 revert 到此前直接 kill 的超时行为（见 LH-3/4）。
无持久状态/提示资产/协议变化。后续可选 TTL/跨进程持久 job 需单独确认。

## 5. 交付结果（2026-12-20）

- 本地 commit（未 push/tag）：`78483b3` — `feat: hand off timed-out bash and
  checks to background jobs`；本收尾文档见所在提交。
- `bash`/`run_check` 超时不再直接 kill：`_BashJob` 保留仍运行进程、Win32 Job
  Object、stdout/stderr 订阅和输出缓冲，`_runBash` 在 timeout 后调用
  `beginBackground()` 并返回 job id（`bash_1` 递增）与
  `TIMEOUT after Nms — command is NOT killed; it continues in the background.`
  （isError=false）；之后正常退出的 job 记录 completed + exit code + 最终输出。
- 新工具 `bash_job`（只在 `createCodingWorkspaceTools` edit 工具面）：
  - `list`（session 中的 jobs/state/elapsed/exit/命令摘要；空态）；
  - `status`（state、elapsed、exit code（未知为 not exited yet）、命令摘要、
    timeout 说明、stdout/stderr 各 ≤5000 字符的头尾有界展示、下一步提示）；
  - `wait`（`wait_ms` 100–30000，默认 5000；等待超时仅返回 running，不杀）；
  - `kill`（唯一主动终止入口；Windows `Win32Job.terminate(1)`，失败回退
    `process.kill(sigkill)`；等 exit ≤2s，再 forceKill ≤1s；state killed）。
  - 未知 id / 缺 job_id / 非法 action → 明确 error；readonly 工具集不暴露。
- 资源边界：active job 上限 8（达到时新 bash 开跑前返回明确 _WorkspaceError），
  记录上限 16（超出清理最旧 completed）。仅内存/当前 workspace session；无自动
  TTL；进程退出时 Job Object 句柄关闭由 OS 清理。后台完整输出仍在内存累积，查询
  展示有界（这是已知限制）。
- `run_check` 超时 → attempt 记 `state: 'backgrounded'`、`job_id`、`timed_out:
  true`、`passed: null`、`elapsed_ms`；不自动重试；文本
  `check … — RUNNING IN BACKGROUND (NOT PASS/FAIL)`（isError=false）+ 下一步提示。
  证据 JSON `status: 'backgrounded'`、`passed: null`、`exit_code: null`、
  `timed_out: true`、`background_job_id`、partial stdout/stderr logs。正常完成
  check 证据移除不再适用的 `tree_terminated`，保留 output_complete 等字段；PASS/
  FAIL/attempts≤2/hints/logs 回归通过。
- 成本：无新依赖/权限，未改 prompt 资产。`bash` description 与新增 `bash_job`
  的 tool schema 约增加 1.4k 源码字符（bash 块 868→1131，bash_job 块约 1164），
  不是零 token；未用精确 tokenizer 测量。已修正任务卡原先“零新增 token”的表述。
- 验证：**163 测试通过**（domain 38、contracts 2、adapters 79、UI 26、app 18；
  新增 2 个 handoff 测试：原 1 个直接 kill 超时测试改为 3 个）。真实证据：
  - `sleep 2` 超时 1000ms → isError=false、bash_1 running、无 after 输出；
    `bash_job status` running；`wait_ms=200` 仍 running；`wait_ms=6000` →
    completed、exit 0、出现 after-timeout/late-after-child、marker 写入；
    list `[completed]`。
  - `sleep 3; printf late > marker; echo late-after-child` 超时 1000ms → kill
    后 `job tree terminated`、state killed、无 stdout；3.5s 后 marker 仍不存在、
    status 仍 killed。
  - Node/npm hang.js `timeout_ms=2000` → run_check RUNNING IN BACKGROUND、
    `hang-start`、job bash_1；证据 backgrounded/passed null/exit null/timed_out
    true/background_job_id；`bash_job status` running → `kill` job tree
    terminated + killed；测试后人工检查 hang.js 残留进程 0。
  - 格式 99 文件 0 待改、架构 59 文件 0 违规、`flutter analyze` 无问题、
    `flutter build windows` Release 成功；无模型调用（0 tokens）。
- 限制：仅 Windows 11 实测；未处理的后台 job 无 TTL，会继续到显式 kill 或进程
  退出；无跨重启/跨连接持久化，无显式后台启动参数；后台输出无 ring buffer/spill；
  20s  isolate 超时限制属于 desktop Observation，不是 bash job。
