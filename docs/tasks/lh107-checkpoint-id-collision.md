# LH-107 编程助手长程任务卡：checkpoint id 并发碰撞加固

> 状态：**已完成（2026-12-21）**。延续临时产物/ID 审计：checkpoint_create id
> 原为 `cp_<UTC 微秒>`，跨进程并发可能同时选中同一目录；追加 secure random
> nonce 并修正存在后缀循环累积 bug。不改 checkpoint 格式/内容/API。

## 1. 风险与修复

- `checkpointCreate` 原：`var id='cp_${DateTime.now().toUtc().microsecondsSinceEpoch}';
  while (Directory(...id).existsSync()) { id='${id}_${suffix++}'; }`。
  不同进程/隔离可同时通过 exists 检查并写入同一 checkpoint 目录，覆盖
  manifest/blob；另外旧循环存在时又追加到上次 id 上（0_1 而非 _1）。
- 生产修复：`baseId='cp_<UTC微秒>_${_bashTempRandom.nextInt(0x100000000)}'`
  （复用共享 Random.secure）；`id=baseId`；存在性 fallback 循环使用
  `id='${baseId}_${suffix++}'`，不再累积。保留 manifest schema/id 校验与
  checkpoint 目录布局/读写/删除语义。
- 不新增文件/依赖/权限/prompt/schema；R1+0。

## 2. 回归

- 新测试 `parallel checkpoint_create calls return distinct ids`：
  同一 coding tools map 上 `Future.wait` 同时8个 checkpoint_create
  （label parallel-checkpoint-i，paths docs.md）；解析 `Created checkpoint cp_...`
  的 id，断言8个互异；逐一 checkpoint_delete 清理本次创建的8个临时快照。
- 旧代码在同一 isolate 内因 exists fallback 仍会得到不同 id（本属性测试不
  稳定复现跨进程竞态）；修复是代码审计触发并确保新 id 自带 nonce，同时修正
  fallback 累积。记录不把测试通过冒充复现旧竞态。

## 3. 成本/风险/回滚

- R1+0；id 字符串略长（下划线+随机数字，现有 regex `[A-Za-z0-9_]+` 与 manifest
  id 规则仍接受）；无数据迁移；Random.secure 实例已有。
- 回滚：移除 nonce 与 baseId 修正恢复旧风险；不建议。

## 4. 交付结果/验证

- `workspace_read_only_tools.dart` checkpoint id 加固；
  `workspace_read_only_tools_test.dart` 新并行8测试与清理。
- 定向：新测试 passed。
- 全量：**328 测试**通过（domain45/contracts2/adapters223/UI33/app25）、
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.133。
- 本地提交（未 push/tag）：`<LH107_FEAT_HASH>` —
  `fix: isolate checkpoint ids across concurrent calls`；随后
  `docs: close LH-107 checkpoint id batch`。

## 5. 未验证与后续

- 未做跨 isolate/跨进程真实同时 checkpoint_create 复现；未覆盖磁盘满/目录
  抢占/随机数学不碰撞；checkpoint 状态/完整 CUA/工程深化待续。
