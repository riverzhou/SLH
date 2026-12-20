# LH-34 编程助手长程任务卡：run_check 目标测试筛选

> 状态：**已完成（2026-12-20）**。承接 LH-32/LH-33 结构化摘要；用户授权长程
> 目标自动排期。本卡给 `run_check` 增加受控 `test_filter`，让模型在拿到失败测试名
> 后能只重跑相关用例；不改变完整检查的默认行为。

## 1. 目标

1. **可选参数与校验**：`test_filter` 可选字符串；非字符串 error；拒绝控制字符；
   trim 后非空且长度≤300；只在找到 check 后校验/执行。
2. **仅内置 test checks**：`dart-test`（dart test `-n` / flutter test
   `--plain-name`）、`python-pytest`（追加 `-k`）、`go-test`（重建为
   `go test -run <arg> ./...`）、`rust-test`（`cargo test --quiet <arg>`）；
   其它 check（如 dart-analyze/node-* 自定义脚本）给明确 unsupported error，不执行。
3. **安全命令追加**：用户 filter 以 POSIX 单引号参数 quote（把 `'` 替换为
   `'\''`），作为一个独立 argv 交给 runner；不拼接表达式/不 eval；拒绝换行等
   控制字符。runner 自己的 regex/substring 语义不变（Dart `-n`/Flutter
   `--plain-name`、pytest -k、Go -run regexp、Cargo substring filter）。
4. **证据/输出**：正常/background evidence 保留原 `command` 并新增
   `executed_command` 与可选 `test_filter`；人读 `command:` 显示实际执行命令，
   有 filter 时加 `test_filter:` 行；attempts/timeout/background/retry/failure_hints/
   test_summary 等均保持。成功/失败仍由真实 exit code/isError 决定。
5. **证据/收尾**：真实 pytest pass/fail + shell-meta 注入无副作用、Go pass/fail、
   Cargo pass/fail 自动测试；Dart pass/fail `.local` 真实 run_check 手工探针；
   Flutter `--plain-name` 仅确认 help flag（未跑完整 Flutter 测试）；全量门禁文档。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-34.1 | 参数校验 + 命令构造 | 4 个内置 runner 正确追加；单引号转义；unsupported/blank/control/type errors 在执行前 | **已完成** |
| LH-34.2 | evidence/输出 | 正常/background `executed_command`、`test_filter`；原 JSON/exit/timeout 等保持 | **已完成** |
| LH-34.3 | 证据 | 新自动测试 pytest/Go/Cargo + 注入安全；Dart 手动真实；Flutter flag 确认；新增2测试 | **已完成** |
| LH-34.4 | 收尾 | 任务卡/quality/README/AGENTS/roadmap/architecture、全量门禁、本地 commit、干净树 | **已完成** |

## 3. 明确不做

- 不支持任意 Node/Jest/Vitest 脚本 filter（`npm run test -- arg` 依赖脚本，可能
  改变语义/不可靠），返回 unsupported error；不执行字符串拼接/`eval`。
- 不改变 project_checks 命令发现、默认 run_check 无 filter 的输出、attempts≤2、
  timeout/后台 handoff、测试摘要解析规则或 edit 权限；不新增工具/依赖/ADR
  （仅是现有 run_check 的可选受控参数）。

## 4. 成本/风险/回滚

- R1：run_check description 372→618 字符（+246）+ schema `test_filter` 可选
  string；收益是失败后能局部重跑；不新增常驻 prompt/工具/资产。
- 风险：filter 是模型输入，已严格单引号转义并拒绝控制字符；仍应视作一个 argv；
  极端超长 regex/耗时仍受 timeout/后台/attempts 约束。runner 行为由各自原生
  filter 语义决定，工具不保证匹配数量/语义；返回 exit code/isError 真实。
- 回滚：revert feature commit；不传 test_filter 时命令/evidence 原字段保持
  （新增 executed_command 仅为附加字段）。

## 5. 交付结果

- **已落地**：`run_check` 解析可选 `test_filter`：非 string/含控制字符/空 trim/
  >300 → error（在 check 发现之后、执行之前）；`_bashSingleQuote` 通过 POSIX
  单引号将 `'` 转成 `'\''` 并把值作为单一 argv。`_commandWithTestFilter`：
  `dart-test`→`dart test -n <q>`/`flutter test --plain-name <q>`；
  `python-pytest`→`<cmd> -k <q>`；`go-test`→`go test -run <q> ./...`；
  `rust-test`→`<cmd> <q>`。其它 id/非 test → 明确 unsupported error。正常和
  background evidence 增 `executed_command` 与可选 `test_filter`（保留原
  `command`）；人读 `command:` 用实际命令并附 `test_filter:` 行；attempts/
  timeout/background/retry/failure_hints/test_summary 不变。
- **R1**：run_check description 372→618 字符（+246）+ schema `test_filter`
  可选 string（minLength1/maxLength300）；无新工具/依赖/ADR/常驻 prompt 资产。
- **证据**：新 `run_check_filter_test.dart`（+2 测试→**227 测试**，domain38/
  contracts2/adapters143/UI26/app18；格式120文件、架构62文件0违规、analyze/
  Windows Release 成功）：
  - pytest 真 fixture：test_ok PASS (`python -m pytest -q -k 'test_ok'`，
    evidence executed_command/test_filter/passed=true，summary failed0 passed1
    skipped0)；test_fail FAIL + failed_tests；非字符串/空白/换行控制符 error；
    dart-analyze unsupported error；filter 注入 `echo PWNED > pwned.txt` 后文件
    未创建；pytest -k 原生表达式行为不改变。
  - Go 真 fixture：`^TestOK$` PASS、`TestWrong` FAIL、failed_tests TestWrong、
    executed_command 含单引号。
  - Cargo 真 fixture：adds_ok PASS 且 cargo summary failed0 passed1 skipped0；
    adds_wrong FAIL + failed_tests。
  - ignored `.local/probe_dart_filter.dart` 对 `.local/lh32_probe/dart` 真实
    run_check：adds numbers PASS、adds wrong FAIL；Flutter 仅确认 help 有
    `--plain-name=<substring>`，未完整执行 Flutter filter。
- **未验证/限制**：Node/Jest/Vitest/自定义 check 不支持 test_filter（明确 error）；
  runner 原生 regex/substring 语义及匹配数由 runner；Go regex 无效等仍按真实
  runner exit；只验证 Windows Git Bash 单引号转义；其它平台未测。
- **本地提交（未 push/tag）**：`546bcc4` — `feat: add safe targeted test filters
  to run_check`；本卡收尾文档另见随后 `docs: close LH-34 ...` 提交。
