# LH-90 编程助手长程任务卡：run_check 显式标记 flaky retry

> 状态：**已完成（2026-12-21）**。本轮沿用编程助手长程目标授权；在既有
> attempts/evidence 上显式标记“首次失败、重试通过”的 flaky 结果，不改变重试
> 策略、不运行额外命令、不新增依赖/权限。

## 1. 目标

`run_check` 已支持 `attempts` 1..2，每个 attempt 有 exit/日志/test_summary；
但“最终 PASS 但前面失败过”的 flaky 结果需要调用者自己比较 attempts 推导。
新增明确标记，让证据与人工输出直接可读：

1. 正常（非 background）run_check 完成且 `passed == true && attempts.length > 1`
   时，记 `flaky = true`；单次 PASS、任何 FAIL、background handoff 不标记 true。
2. 正常 run_check 的 evidence JSON 总是包含 `flaky` 布尔（单次 PASS/FAIL 为
   false；重试成功为 true）；background 分支不新增假值（其状态尚未最终）。
3. 仅当 `flaky == true` 时 human 输出在 attempts 行之后增加：
   `flaky: true (passed on attempt 2 after 1 failing attempt(s); per-attempt
   evidence retained)`（动态 attempt 数）；普通 PASS/FAIL 不增加该行。
4. 不改变 attempts 循环、重试次数、退出码、test_summary、日志文件/evidence
   路径与失败提示；只是派生字段/报告。
5. 扩展既有真实 flaky retry（python-pytest，第一次 assert 失败、第二次通过）
   测试断言 flaky 输出/JSON；既有真实 pass/fail evidence 测试断言 flaky=false；
   全量门禁/文档/commit。

## 2. 明确不做

- 不自动重试超过 attempts 1..2，不调大默认 attempts，不改变超时/退出码/
  background 语义；不把一次重试成功说成“稳定/无 flake”。
- 不实现跨运行 flaky 历史统计、概率/置信度、自动隔离/重跑策略、coverage 或
  CI 集成；不新增工具/schema/属性/依赖/prompt 资产。
- 不新增 test_failure_parser 解析行为，不改 custom check 的摘要限制；不写
  workspace/源文件/观察哈希。

## 3. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-90.1 | flaky 派生逻辑/evidence 字段 | 仅正常路径 passed&&attempts>1 为 true；单 pass/fail false；background 不加假值 | **已完成** |
| LH-90.2 | human 输出/description | 仅 flaky true 打印 attempts 后一行；描述说明 evidence flaky:true；R1 +102 | **已完成** |
| LH-90.3 | 既有真实测试断言/门禁/文档 | flaky pytest retry 输出/JSON 为 true；普通 pass/fail evidence flaky=false；301 测试通过/build/docs/commit | **已完成** |

## 4. 成本、风险与回滚

- R1：`run_check` description 926→1028 ASCII 字符（+102，约26 token 本地粗估、
  非 provider tokenizer），说明 evidence 标记与输出；无新工具/schema/依赖。
  收益：模型和人类可从 evidence/输出直接识别“重试后通过”的 flaky 结果，避免
  把它当一次直接通过；失败 attempts 日志/摘要仍在原路径。
- 风险：`flaky: true` 只表示本次 attempts 中重试成功，不等于统计 flaky 概率，
  也不是跨运行稳定性结论；真正失败仍 PASS? 只有 passed 才 true。不影响独立
  `run_check` 的重试/退出逻辑；background 不写 flaky 避免把未完成说成非 flaky。
- 回滚：移除 flaky 派生/字段/输出/断言即恢复原证据格式；旧 evidence 仍有效。

## 5. 交付结果

- `workspace_read_only_tools.dart`：
  - `final flaky = passed && attempts.length > 1;`（正常最终路径）；
  - evidence JSON 正常路径新增 `'flaky': flaky`；
  - 人类输出 attempts 行后仅 flaky 时写
    `flaky: true (passed on attempt N after N-1 failing attempt(s); per-attempt
    evidence retained)`；
  - run_check description 追加 retry fallback 标记说明。
- 测试：`project_checks_test.dart` 真实 pass/fail evidence 分别断言
  `passJson['flaky'] == false`、`failJson['flaky'] == false`；
  `test_failure_parser_test.dart` 既有真实 flaky pytest retry 测试增加
  human 输出包含 flaky 行与 `json['flaky'] == true` 断言（未新增/删除测试数）。
- 全量门禁：**301 测试通过**（domain43/contracts2/adapters204/UI29/app23）、
  格式135、架构71、`flutter analyze` 无问题、Windows Release 成功；无新依赖。
- 文档：README/AGENTS/roadmap/architecture/quality §4.116。
- 本地提交（未 push/tag）：`<LH90_FEAT_HASH>` —
  `feat: report flaky retry outcomes in check evidence`；随后
  `docs: close LH-90 flaky evidence batch`。

## 6. 未验证与后续

- 仅验证既有单次真实 pytest retry；未实现跨运行 flaky 统计、probability/CI；
  未改变真实失败/超时/background 的 evidence 语义（已有断言保持）。
- 未验证其他语言 runner 的 flaky 输出（flaky 标记只依赖 exit code attempts，
  与 runner 无关）；C4 受控输入仍等待用户确认。
