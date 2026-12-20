# LH-103 编程助手长程任务卡：共享 bash 临时脚本并发碰撞修复

> 状态：**已完成（2026-12-21）**。在做 LH-102 全量门禁时捕获此前被当作
> “transient compact failure”的真实失败：并行 bash 临时脚本重名导致命令互相
> 覆盖。修复临时脚本唯一命名，并加可复现的并行回归测试；不改 bash 语义。

## 1. 捕获到的真实失败

- LH-102 compact 全量 adapters 约9s失败：
  `test_failure_parser_test.dart: run_check records structured summaries from
  real pytest, Go, Cargo and Node failures [E]`；
  预期 `test_summary: node-test failed=1 passed=1 skipped=0`，实际
  `check node-test ... exit code 127`，stderr:
  `C:\...\Temp\slh_bash_cmd_24080_1797807998764817.sh: line 1: gradle: command
  not found`，而实际 run_check 命令是 `npm run test`。
- 同一全量 `-r expanded` 重跑 218 tests 通过；再跑 compact 又失败。说明不是
  可忽略的 reporter 问题，而是并发下真实串扰；此前仅记作“transient”不够。
- 根因：`workspace_read_only_tools.dart` `_runBash` Windows 临时脚本名仅
  `slh_bash_cmd_${pid}_${DateTime.now().microsecondsSinceEpoch}.sh`。Dart test
  suites 可共享 pid，Windows 时间戳分辨率/并行调用可使同一微秒值碰撞；两个
  `_runBash` 同步写入同一 scriptFile，第二个命令（并发测试的 gradle test）
  覆盖第一个（node test 的 npm 脚本），bash 实际执行错误命令。

## 2. 修复

1. `workspace_read_only_tools.dart` 增加 `import 'dart:math';`，顶层
   `final Random _bashScriptRandom = Random.secure();`。
2. 临时脚本名追加 `${_bashScriptRandom.nextInt(0x100000000)}`（32位密码学随机
   nonce），保留 pid/时间戳便于定位；无路径语义/命令构造/权限/环境改变。
3. 新回归测试 `workspace_read_only_tools_test.dart`：
   `parallel bash commands use distinct temp scripts and keep their output`：
   `Future.wait` 同时发起 16 个 `bash` 工具调用，每个打印唯一
   `parallel-command-$i`，逐一断言 isError=false 且输出含自己的唯一文本。
   旧命名真实复现失败：i=3 结果只含 `parallel-command-4`（脚本被覆盖）；
   修复后定向 1 test 通过。
4. 全量门禁/文档/commit（与 LH-102 同批本地提交）。

## 3. 明确不做

- 不改 bash executable/wrapper/超时/后台 job/permission/输出/脚本清理策略。
- 不加共享锁/串行化（会降低并行度）；用独立随机 nonce 消除碰撞。
- 不宣称 32位随机数数学绝对不碰撞；概率极低（2^-32 每时间戳碰撞窗口），
  足以消除此前同微秒必然/高概率碰撞；无跨机器/持久脚本命名要求。

## 4. 成本、风险与回滚

- R1 +0；每次 Windows bash 调用增加一次 Random.secure 32位取值及文件名长度；
  无新依赖/权限/存储格式。脚本仍为 systemTemp 单次文件并按原逻辑清理。
- 回滚：移除 random nonce/测试恢复旧名即重现并发串扰，不建议；无数据迁移。

## 5. 交付结果/验证

- 生产：`workspace_read_only_tools.dart` 随机 nonce 临时脚本名；导入 dart:math。
- 测试：新并行 16 bash 回归，旧实现失败（i3 得到 i4 输出）、新实现通过。
- 定向：该测试 1 passed；`desktop_input_tools_test.dart` 6 tests通过。
- 全量（最终）：**324 测试**通过（domain45/contracts2/adapters219/UI33/app25）、
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.129（含观察到的
  compact 失败原文摘要）。
- 本地提交（未 push/tag）：`<LH102_103_FEAT_HASH>` —
  `fix: reject minimized desktop windows and isolate bash scripts`；
  随后 `docs: close LH-102 and LH-103 robustness batches`。

## 6. 未验证与后续

- 仅 Windows 并行脚本碰撞；不覆盖所有并发/杀进程/磁盘满/临时目录攻击场景；
  不改变历史 quality §4.122 记录的第一次 transient 观察（本次首次提供可复现
  根因和回归）；完整 CUA/工程深化待续。
