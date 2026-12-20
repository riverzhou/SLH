# LH-92 编程助手长程任务卡：coverage_summary 报告上限 2→8 MiB

> 状态：**已完成（2026-12-21）**。本轮沿用编程助手长程目标授权；将只读覆盖率
> 工具的报告上限从 2 MiB 提高到 8 MiB，仍保持有界读取与全部 fail-closed 校验。

## 1. 目标/背景

LH-84–91 的 `coverage_summary` 支持 LCOV/Go/coverage.py/Istanbul 四格式，但共享
上限 2 MiB。真实项目的 `coverage-final.json`（statementMap/branchMap 含每语句
列位置）或大仓库 LCOV/coverage.json 常超过 2 MiB，工具会直接拒绝而无法查看覆盖
缺口。将共享上限提高到 8 MiB，仍为单文件硬上限、不读/写其他内容：

1. `coverage_lcov.dart` 的共享常量重命名为 `maxCoverageReportBytes =
   8 * 1024 * 1024`（旧名 `maxLcovReportBytes` 只在本轮改动前使用，非公共 API；
   仍为库内 private 约定但跨文件直接 import 的内部常量）。
2. `workspace_read_only_tools.dart` 的声明长度/实际读取长度两处检查改用新常量；
   `coverage_summary` description 的 `>2 MiB` 改为 `>8 MiB`（同长度，R1 +0）。
3. 不改变其他校验：workspace canonical/containment、UTF-8 严格解码、各 parser
   字段/区间/文件数上限（5000）、max_files、输出≤12000、BOM 剥离、只读/不执行
   命令、不打开报告引用源文件、报告 SHA-256 仍原始 bytes。
4. 测试：既有有效 LCOV 测试追加一个 >2 MiB 且 <8 MiB 的真实 LCOV 报告
   （约 2 MiB 被忽略 VER 填充 + 有效 SF/DA），断言成功且 line coverage 1/2
   (50.0%)；既有超限拒绝用例改成 `8 MiB + 1` bytes（含超限 error 断言）；其他
   6 个 coverage 测试保持。
5. 全量门禁/文档/commit。

## 2. 明确不做

- 不再提高上限/不做流式解析/不做分片或多报告合并；不读 >8 MiB 文件（声明长度
  或实际读取长度超过均拒绝）。
- 不改变 parser 字段校验、指标语义、输出格式/预算、工具 schema、依赖、权限、
  prompt；不新增工具/参数。
- 不声称已用真实大型 Jest/nyc/coverage.py 报告验证；本轮大 LCOV 是手工构成
  的超过旧上限的有效格式 fixture，不是完整真实项目。

## 3. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-92.1 | 共享 8 MiB 常量与两处读取检查 | >2MiB 有效测试报告成功；8MiB+1 声明/读取均拒绝；描述一致 | **已完成** |
| LH-92.2 | 现有测试扩展/门禁 | 有效 LCOV 大报告 line 1/2；超限用例改 8MiB+1；302 测试、格式135、架构71、analyze/Release 通过 | **已完成** |

## 4. 成本、风险与回滚

- R1：description 只把 `2`→`8`（长度不变，+0）；无新工具/schema/依赖/prompt。
- 资源：单报告最大读取 8 MiB（旧 2 MiB 的4倍），内存/解析时间随之有界增加；
  仍为只读单文件，文件数/区间/输出限制不变；对大 JSON 的解析仍受同一结构校验。
- 回滚：把常量恢复为 2 MiB、描述 2 MiB、超限测试改回即可；解析器/语义不变。

## 5. 交付结果

- `coverage_lcov.dart`：`maxCoverageReportBytes = 8 * 1024 * 1024`。
- `workspace_read_only_tools.dart`：两处 `maxLcovReportBytes`→
  `maxCoverageReportBytes`；description `malformed or >2 MiB`→`>8 MiB`。
- `coverage_summary_test.dart`：首个测试追加 `coverage/large.info`
  （`VER:<2 MiB+100 'x'>\nSF:lib/big.dart\nDA:1,1\nDA:2,0\nend_of_record\n`），
  断言 isError=false、files1、line coverage 1/2 (50.0%)；oversized 用例
  `'x' * (8 * 1024 * 1024 + 1)` 仍 fail-closed "too large"；全套 6 coverage
  测试通过。
- 全量门禁：**302 测试通过**（domain43/contracts2/adapters205/UI29/app23）、
  格式135、架构71、`flutter analyze` 无问题、Windows Release 成功；无新依赖。
- 文档：README（当前覆盖率小节上限）、AGENTS（当前描述）、roadmap/
  architecture/quality §4.118。
- 本地提交（未 push/tag）：`<LH92_FEAT_HASH>` —
  `feat: raise coverage report read limit to 8 MiB`；随后
  `docs: close LH-92 coverage limit batch`。

## 6. 未验证与后续

- 未用真实 >2 MiB 的 Istanbul/coverage.py/Go 报告验证（大 LCOV fixture 覆盖共享
  读取/大小边界）；仍不支持流式/更大报告；未验证内存峰值/其他平台。
- 不改变 C4 受控输入确认门；该决策仍等待用户选择 A/B/C/D。
