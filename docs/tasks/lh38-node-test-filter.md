# LH-38 编程助手长程任务卡：Node / Jest / Vitest 的 test_filter

> 状态：**已完成（2026-12-20）**。承接 LH-33（Node 测试摘要）、LH-34/37
> （test_filter）；用户授权长程目标自动排期。本卡让受控 Node 测试脚本可以只重跑
> 匹配用例，仍只走各 runner 原生 filter，不做任意脚本参数猜测。

## 1. 目标

1. **发现时保留脚本信息**：`_ProjectCheckSpec` 为 `package.json#scripts.<name>` 的
   Node 检查保存可选 `nodeManager`（npm/pnpm/yarn/bun）与 `nodeScriptBody`；
   其它生态为 null；不改检查 id/command/source。
2. **脚本体 runner 识别**（`_nodeTestRunner`）：`node --test` token → `node-test`；
   `jest`/`vitest` 命令或路径 token（含 `.js/.mjs/.cmd`、`jest/bin/jest.js`、
   `vitest/vitest.mjs`）→ 对应名称；其它（如 `echo`、脚本套脚本）→ null。
3. **仅 npm/pnpm 安全转发**：`node-*` 且 kind 含 test 的检查经
   `_commandWithTestFilter`：
   - Node 内置：npm `run ... -- --test-name-pattern=<quoted>`；pnpm 直接
     `run ... --test-name-pattern=<quoted>`；
   - Jest/Vitest：npm `run ... -- -t <quoted>`；pnpm `run ... -t <quoted>`。
   yarn/bun、未识别 runner/脚本返回不支持 error；不把 `--` 传给 pnpm（实测 pnpm
   把 `--` 当字面参数，导致 Jest 失败）。
4. **证据/收尾**：description/error 文案更新（Node 脚本体识别 + npm/pnpm）；
   自动测试 Node 内置 `node --test` 经 npm 与 pnpm 真实 pass/fail/unsupported；
   ignored `.local/lh33_tools` 的 Jest/Vitest 经真实 run_check 手探针；全量门禁文档。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-38.1 | Script fields + runner detect + npm/pnpm command | `node --test`/Jest/Vitest 检测；npm 加 `--`、pnpm 不加；未知/其它 manager null | **已完成** |
| LH-38.2 | 错误/描述/回归 | 支持列表与错误文案；旧七个内置 filter 不变；无脚本体时不影响 | **已完成** |
| LH-38.3 | 证据 | Node 内置 npm+pnpm 自动真 run_check；Jest/Vitest ignored 手探针 pass/fail | **已完成** |
| LH-38.4 | 收尾 | 任务卡/quality/README/AGENTS/roadmap/architecture、全量门禁、本地 commit、干净树 | **已完成** |

## 3. 明确不做

- 不支持 yarn/bun 参数转发（未实测，不猜）；不支持脚本内嵌套调用/任意命令重新
  解析；不修改脚本内容、不执行任意参数注入（仍单引号 argv）。
- 不改 test_summary parser、run_check 执行/超时/后台/attempts/exit 语义，不新增
  工具/schema 字段/依赖/ADR/prompt 资产；Node/Jest/Vitest 手探针工具继续只在
  ignored `.local`。

## 4. 成本/风险/回滚

- R1：run_check description 700→824 字符（+124）；无新 schema 字段。脚本字段是
  内存元数据，不写盘/不透露进输出。
- 风险：package manager 参数转发行为已实测 npm（需 `--`）与 pnpm（不能加 `--`）；
  runner 由脚本体正则识别，动态/包装脚本无法识别 → unsupported error；filter
  仍由原生 runner regex/phrase 解释。回滚 revert feature commit。

## 5. 交付结果

- **已落地**：`_ProjectCheckSpec` 为 Node `package.json` 检查保存内存可选
  `nodeManager`/`nodeScriptBody`；`_nodeTestRunner` 识别 `node --test`、Jest/
  Vitest 命令/路径（含 `jest/bin/jest.js`、`vitest.mjs`）；`_commandWithTestFilter`
  对 node-* 且 kind 含 test 的脚本：Node 内置 `--test-name-pattern=<quoted>`、
  Jest/Vitest `-t <quoted>`；npm 使用 ` -- <args>` 转发，pnpm 不加 `--`（实测
  pnpm 传 `--` 会让 Jest 找不到测试）；yarn/bun、未识别脚本返回 unsupported。
  错误文案与 description 更新（description 700→824，+124）；旧7个内置 filter/
  schema/校验/evidence 字段保持。
- **自动测试**：`run_check_filter_test.dart` 新增1测试→**230 测试**
  （domain38/contracts2/adapters146/UI26/app18；格式120、架构62、analyze/Windows
  Release 通过；无模型调用0 tokens、无新 pub 依赖/许可）：Node 内置 fixture 经
  npm 真实 run_check：filter adds numbers PASS、command
  `npm run test -- --test-name-pattern='adds numbers'`、evidence executed_command
  对应、summary node-test failed0 passed1 skipped0；adds wrong FAIL、failed_tests
  adds wrong；加 pnpm-lock 后 pnpm filter adds numbers PASS、
  command `pnpm run test --test-name-pattern='adds numbers'`（无 `--`），adds wrong
  FAIL；echo 脚本 filter → unsupported error。
- **手探针**：ignored `.local/lh33_tools/probe_jest`（发现 manager=pnpm）filter
  adds numbers PASS、`pnpm run test -t 'adds numbers'`、summary jest failed0
  passed1 skipped1；adds wrong FAIL、failed_tests adds wrong。probe_vitest
  （manager=npm）filter adds numbers PASS、`npm run test -- -t 'adds numbers'`、
  summary vitest failed0 passed1 skipped1；adds wrong FAIL、failed_tests
  math.test.js > math > adds wrong。临时工具未入库。
- **限制/未验证**：仅 npm/pnpm 参数转发；yarn/bun 未支持；脚本体保守正则、
  动态/包装脚本→unsupported；runner filter 原生 regex/phrase 语义；Jest/Vitest
  失败时 passed 可能 unknown；Windows 实测，其他平台未测。
- **本地提交（未 push/tag）**：`79d3309` — `feat: add Node Jest and Vitest test
  filters`；本卡收尾文档另见随后 `docs: close LH-38 ...` 提交。
