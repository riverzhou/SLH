# LH-105 编程助手长程任务卡：并行大输出 bash spill 文件碰撞修复

> 状态：**已完成（2026-12-21）**。延续 LH-103 的并发临时文件审计：发现
> bash 大输出 spill 日志同样只用时间戳命名，会相互覆盖；修复并加真实并行回归。

## 1. 问题/真实复现

- `workspace_read_only_tools.dart` 大输出（`full.length > 24000`）保存到
  `Directory.systemTemp/slh_code_runs/bash_${DateTime.now().microsecondsSinceEpoch}.log`；
  与 LH-103 临时脚本同类：并发调用可得到同一微秒值并覆盖同一 spill 文件。
- 新测试先沿用旧命名运行：同时 12 个 bash 各输出 >24000 的
  `parallel-large-$i-...`，结果文件 `i=0` 实际读取内容为 `parallel-large-6-...`
  （File.readAsStringSync 断言失败），证明并发 spill 串扰不是猜测。

## 2. 修复

1. `workspace_read_only_tools.dart`：
   - 将顶层 `_bashScriptRandom` 重命名 `_bashTempRandom`（同一
     `Random.secure()` 实例用于临时脚本与 spill）；
   - spill 文件名改为
     `bash_${DateTime.now().microsecondsSinceEpoch}_${_bashTempRandom.nextInt(0x100000000)}.log`；
   - 仅命名改变，不改大输出阈值 24000、截断展示、spill 目录/内容/清理策略/
     返回路径/命令语义。
2. 新真实回归测试 `workspace_read_only_tools_test.dart`：
   `parallel large bash outputs use distinct spill files`：
   - `Future.wait` 同时12个 bash，每命令生成约24010字符的
     `parallel-large-$i-xxx…` 输出，触发大输出保存；
   - 逐一断言 isError=false、输出含 `output truncated`、可解析
     `spill: <path>`（停止于状态行 `]`）；
   - 逐路径读取文件，断言内容含自身 `parallel-large-$i-`；
   - 断言12个 spill 路径互不相同；
   - finally 尽力删除本次生成的临时 spill 文件（不删工作区文件）。
3. 全量门禁/文档/commit。

## 3. 明确不做

- 不改 bash 执行/wrapper/脚本命名修复（LH-103 已做）/超时/后台/摘要解析/权限/
  描述/schema/prompt/依赖。
- 不声称覆盖系统临时目录被其他程序抢占、磁盘满、创建文件竞态、随机碰撞
  数学绝对不可能；只消除时间戳命名确定的覆盖风险。
- 不清理历史遗留 spill/日志（现有行为保留）；测试只清自己新建的路径。

## 4. 成本/风险/回滚

- R1 +0；仅大输出 spill 路径多一个加下划线的32位随机 nonce；Random.secure
  已有实例复用，无新依赖/权限/持久化格式。
- 风险：随机碰撞概率 2^-32；文件名略长；不影响原 test/生产逻辑。回滚：移除
  nonce/恢复旧文件名，原始并发覆盖复现；无迁移。

## 5. 交付结果/验证

- 生产：`workspace_read_only_tools.dart` spill 文件名加 `_bashTempRandom` nonce
  （并重命名共享随机实例）。
- 测试：新12并行大输出 spill 回归；旧时间戳命名真实失败（i0 读到 i6 内容），
  修复后定向通过；LH-103 临时脚本回归保持。
- 全量：**326 测试**通过（domain45/contracts2/adapters221/UI33/app25）、
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.131。
- 本地提交（未 push/tag）：`<LH105_FEAT_HASH>` —
  `fix: isolate parallel bash spill files`；随后
  `docs: close LH-105 bash spill collision batch`。

## 6. 未验证与后续

- 仅本机 Windows 并行大输出；不覆盖磁盘满/临时目录攻击/跨机器；
  完整 CUA/工程深化待续。
