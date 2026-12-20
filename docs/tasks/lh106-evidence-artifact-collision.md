# LH-106 编程助手长程任务卡：并行 run_check evidence 文件名防碰撞加固

> 状态：**已完成（2026-12-21）**。继续 LH-103/105 的运行时临时产物并发审计：
> run_check evidence JSON/stdout/stderr base 仅由 check id + ISO 时间戳构成，
> 并发同 check 可能同微秒覆盖；追加32位 secure random nonce，并加并行证据路径
> 互异回归。此风险为代码审计确定的命名竞态，未在本机单次测试中复现旧失败。

## 1. 风险

- `workspace_read_only_tools.dart` run_check 的 evidenceDir 固定
  systemTemp/slh_code_evidence；`stamp =
  DateTime.now().toUtc().toIso8601String().replaceAll(non-alnum,'')`；
  `base='check_<sanitized-id>_$stamp'`，后写 stdout/stderr/attempt logs/evidence
  json。两个并行 run_check 同 check 若时间戳碰撞会写到同一组文件，后者覆盖前者
  证据（非命令执行串扰）。
- 同类修复 LH-103/105 已为 bash script/spill 加 nonce；本次保持不泄露内容/
  不改变 evidence schema/路径目录/字段。

## 2. 修复

1. `workspace_read_only_tools.dart` run_check evidence base 追加
   `_${_bashTempRandom.nextInt(0x100000000)}`（复用共享 Random.secure 实例），
   保留 check id sanitize、时间戳、所有文件名后缀/内容/清理行为不变。
2. 新回归 `workspace_read_only_tools_test.dart`：
   `parallel run_check calls keep distinct evidence artifacts`：
   - 测试 workspace 写 package.json scripts.test=`node -e "console.log('ok')"`；
   - 同时 Future.wait 两个 run_check（两个独立 coding tool map、node-test）；
   - 两结果均 isError=false；正则解析 `^evidence: (.+)$`，断言两个路径不同且
     File 存在；
   - 不修改生产 schema/evidence JSON/阈值。
3. 全量门禁/文档/commit。

## 3. 观察/明确不做

- 本机单次对照：把 base 临时改回旧时间戳命名，定向并行测试仍通过（两 run_check
  完成时间未碰撞）；因此不宣称该测试稳定复现旧覆盖，只是属性断言/未来回归
  守卫。修复由代码审计触发，不把“测试通过”冒充已证明旧 bug 必然触发。
- 不改 run_check 执行/attempts/日志内容/JSON 字段/返回顺序/安全筛选/依赖/
  描述/schema/prompt；不覆盖所有微秒、磁盘满、临时目录攻击。

## 4. 成本/风险/回滚

- R1 +0；每个 run_check 的 base 多下划线+10位随机数字，复用已有 Random.secure；
  无新依赖/存储格式/权限。
- 回滚：移除 nonce 恢复检查 id+时间戳；风险回到潜在覆盖；无数据迁移。

## 5. 交付结果/验证

- 生产：`workspace_read_only_tools.dart` evidence base 追加 secure nonce。
- 测试：新并行 run_check 证据路径互异回归（新增 dart:convert import）；定向
  1 passed；LH-103/105 并发临时脚本/spill 回归保持。
- 全量：**327 测试**通过（domain45/contracts2/adapters222/UI33/app25）、
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.132。
- 本地提交（未 push/tag）：`<LH106_FEAT_HASH>` —
  `fix: isolate parallel run-check evidence artifacts`；随后
  `docs: close LH-106 evidence collision batch`。

## 6. 未验证与后续

- 仅代码审计 + 属性并行测试；旧命名未在本机复现碰撞；未覆盖临时目录攻击/
  磁盘满/跨机器；完整 CUA/工程深化待续。
