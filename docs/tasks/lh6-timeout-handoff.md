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
