# LH-78 编程助手长程任务卡：自定义检查的安全测试筛选模板

> 状态：**已完成（2026-12-21）**。本轮沿用编程助手长程目标授权；在既有可信
> `SLH_PROJECT_CHECKS` 边界内补齐自定义语言检查的目标测试筛选，不扩大权限。

## 1. 目标

LH-75 的任意语言自定义检查此前可用，但 `run_check.test_filter` 对自定义项一律
拒绝，用户无法在统一证据闭环里只跑目标测试。新增：

1. `SLH_PROJECT_CHECKS` 每项可选 `test_filter_template`（仅 `kind:"test"`）；
   必须是 ≤4096 字符单行可信命令模板，且恰好包含一个 `{filter}` 占位符。
2. `run_check` 有 `test_filter` 且自定义项配置了模板时，用**既有** shell 单引号
   转义把用户输入替换进 `{filter}`，执行模板；无模板仍明确 error；未给 filter
   时始终执行原 `command`，模板不参与。
3. 沿用输入边界（trim 非空≤300、拒绝控制字符）、timeout/后台/attempts/日志/
   evidence；`executed_command` 记录展开后的真实命令、`test_filter` 记录原值；
   不新增权限/依赖。
4. 回归覆盖模板真实执行、参数原样到达、shell 注入只作一个参数、非法模板
   fail-closed；全量门禁、文档/本地 commit。

## 2. 边界与不做

- 模板只来自可信用户进程环境/嵌入覆盖，不接受工作区/模型提供；不引入通用
  `test_filter` 插值/任意 shell 二次展开；只用一次 `{filter}` 替换。
- 不新增自定义结构化测试摘要 parser/coverage；不改变内置检查过滤规则，不自动
  发现/安装 runner，不推断命令。未给 test_filter 时不使用模板。
- 不做 shell 字符串以外的新表达式语言、不读取模板目标文件、不改变权限模型。

## 3. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-78.1 | 配置 schema 扩展 | `test_filter_template` 严格校验（kind=test/单行≤4096/恰好一个 `{filter}`/类型），错误 fail-closed | **已完成** |
| LH-78.2 | 安全筛选执行 | 自定义+filter 使用模板替换并复用 `_bashSingleQuote`；无模板仍拒绝；无 filter 仍用原 command；evidence 准确 | **已完成** |
| LH-78.3 | 回归与收尾 | 真实 bash 模板执行/注入防护；6 组非法模板配置断言；全量 290 测试/build；文档与 commit | **已完成** |

## 4. 成本、风险与回滚

- R1：`project_checks`/`run_check` description 分别 +50/+81 ASCII 字符（共 +131，
  约 33 token 本地粗估、非 provider tokenizer）；不新增 schema 属性/字段类型
  （`test_filter` 已存在）/prompt 资产/依赖。
- 安全：模板仍是用户可信环境配置；filter 通过既有 `_bashSingleQuote` 变为一个
  带单引号 argv，不解释分号/引号。测试证明 `x'; touch injected.txt; #` 只出现在
  stdout 且不产生文件。模板字符串仍允许可信 shell 语法（同 `command`），不扩大
  可执行来源。
- 回滚：本提交可整体 revert；移除可选字段/模板替换后恢复 LH-75 的“自定义项不
  支持 test_filter”行为。

## 5. 交付结果

- `trusted_project_checks.dart`：`TrustedProjectCheckSpec.testFilterTemplate`；
  配置白名单加入 `test_filter_template`；kind 必须为 `test`、类型字符串、trim
  非空≤4096、无控制字符、`{filter}` 恰好一次；错误带 `checks[i].test_filter_template`。
- `workspace_read_only_tools.dart`：`_ProjectCheckSpec.testFilterTemplate` 透传；
  `_commandWithTestFilter` 对 `isCustom` 使用 `_bashSingleQuote(filter)` 替换唯一
  `{filter}`；无模板返回 null → 沿用原错误（更新为提及 custom checks with
  test_filter_template）；未指定 filter 时 `run_check` 仍使用 `command`。
  description 同步。
- 回归（`trusted_project_checks_test.dart`）：原 5 个测试扩展 6 组非法模板配置
  （非 test kind / 非字符串 / 缺占位符 / 两个占位符 / 多行 / 超长）；新增 1 个
  真实 bash 测试：无 filter 用原 command；filter=`needle` 输出 `filtered:needle`，
  evidence 的 `executed_command` 含单引号转义且 `test_filter` 保留原值；filter=
  `x'; touch injected.txt; #` 原样作为 printf 参数输出且工作区无 `injected.txt`。
- 全量门禁：**290 测试通过**（domain43/contracts2/adapters193/UI29/app23）、
  格式 130、架构 67、`flutter analyze` 无问题、Windows Release 成功；无新依赖。
- 文档：ADR 0009 补记、README/AGENTS/roadmap/architecture/quality §4.105 同步。
- 本地提交（未 push/tag）：`<LH78_FEAT_HASH>` —
  `feat: add custom check test filter templates`；随后
  `docs: close LH-78 custom filter template batch`。

## 6. 未验证与后续

- 未运行真实 Ruby/PHP/Swift/Elixir runner 的模板样本；仅以真实 bash printf
  参数证明模板替换与注入防护，真实 runner 的命令语法由用户模板负责。
- 未实现自定义测试摘要/coverage；仍然只允许一个占位符/单行模板；未给 filter
  时模板不使用。更高级资源操作/受控输入等仍按路线图待确认。
