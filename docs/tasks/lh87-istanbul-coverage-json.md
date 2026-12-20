# LH-87 编程助手长程任务卡：coverage_summary 支持 Istanbul coverage-final.json

> 状态：**已完成（2026-12-21）**。本轮沿用编程助手长程目标授权；为既有只读
> `coverage_summary` 增加 Istanbul `coverage-final.json` 格式支持，仍不运行测试/
> 覆盖工具、不写文件、不新增依赖/权限。

## 1. 目标

JS/TS 生态的 Jest/nyc/Vitest 常输出 Istanbul `coverage-final.json`（按文件路径为
key 的 map，含 statementMap/s、branchMap/b）。让 `coverage_summary` 在 JSON 分派
中识别并只读汇总该格式：

1. JSON 解析成功后，若顶层 map 不是 coverage.py `files` 结构、且文件值含
   `statementMap`/`branchMap`/`s`/`b` 之一，则按 Istanbul 解析；否则保持
   coverage.py 分支。非法 JSON 统一 `Invalid JSON coverage report: not valid
   JSON...`；Istanbul 错误前缀 `Invalid Istanbul coverage JSON report: ...`。
2. 严格解析顶层非空≤5000 文件、key 非空字符串、文件值对象、`statementMap`/`s`
   对象；每条语句 id 字符串、range.start/end 对象、start.line≥1、end.line≥start.line、
   `s[id]` 为 int≥0；`branchMap`/`b` 必须成对且均为 Map；每个 branchMap id 对应
   b[id] 为 List<int≥0>（缺失/非 list/非法 count fail-closed）；忽略 `path`/`fnMap`/
   `f`/`all` 等本摘要不需要字段。
3. 行覆盖由 statementMap 的整数行区间与 s counts 推导：所有语句区间并集行数 =
   linesFound，hit>0 语句区间并集行数 = linesHit（区间合并，不按巨大范围展开）；
   未覆盖行样本由区间差集取前 12 行；分支覆盖为 branchMap/b 各 arm 计数，found=
   arm 总数、hit=count>0 的 arm 数。
4. 专用 header、`format: istanbul JSON`、报告 SHA-256、files、总 line coverage、
   branch coverage；按最差 line 覆盖率排序文件，每文件 lines/branches hit/found %
   与 ≤12 `uncovered_lines`；沿用 max_files1..100默认20/≤12000/≤2MiB/UTF-8/
   workspace containment；路径仅展示标签，不打开/读取/哈希 JS/TS 源文件；外部路径
   脱敏。
5. 用与 coverage-final 相同结构的多文件 fixture 验证区间/分支/排序/脱敏/
   未覆盖样本/畸形（9 个 Istanbul 非法结构）；已有 LCOV/Go/Python 测试保持；全量
   门禁/文档/commit。

## 2. 明确不做

- 不运行 Jest/nyc/Vitest/Node coverage、不转换/生成 Istanbul JSON、不写文件或改
  `_observedHashes`；不打开/读取/哈希 Istanbul 引用的 JS/TS 源文件。
- 不解析 V8 raw coverage、text summary、LCOV 以外的 Istanbul HTML、`coverage-summary.json`；
  不实现函数覆盖（`f`/`fnMap`）、语句数/语句明细、diff coverage、阈值 gate 或
  报告合并；不把派生行覆盖称作 Istanbul 官方 statement 覆盖。
- 不新增工具/schema 属性/依赖/提示资产；不改 LCOV 行/分支、Go statement、
  coverage.py statement/branch 的语义与已有边界。

## 3. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-87.1 | 新 `coverage_istanbul_json.dart` | 形状识别、严格 statementMap/s/branchMap/b 校验、≤5000文件、区间并/差集行覆盖、路径脱敏、畸形 fail-closed | **已完成** |
| LH-87.2 | `coverage_summary` JSON 分派/输出 | 顶层 JSON 先识别 Istanbul；专用 header/format/line+branch totals/最差排序/≤12 uncovered；仍只读 | **已完成** |
| LH-87.3 | 多文件 fixture + 9 个非法结构/门禁/文档 | 行 6/10 (60.0%)、分支 1/4 (25.0%)、文件/未覆盖样本/外部路径脱敏正确、报告字节不变；299 测试/build/docs/commit | **已完成** |

## 4. 成本、风险与回滚

- R1：`coverage_summary` description 852→1045 ASCII 字符（+193，约48 token 本地
  粗估、非 provider tokenizer），说明第四种格式与 derived line/branch 语义；无新
  工具/schema/依赖/prompt。收益：JS/TS 项目可直接查看 Istanbul coverage-final 的
  行/分支缺口，无需转换。
- 安全：仅读取 workspace 内已有 JSON 报告（UTF-8/≤2MiB/containment/≤5000文件/
  输出上限）；严格类型与区间校验，畸形 fail-closed；区间合并避免按恶意超大行号
  展开；不打开/不执行引用文件/内容；路径脱敏；不写 workspace/`_observedHashes`。
- 回滚：移除 parser、Istanbul 分派分支、描述/测试即恢复 LH-86 的三种格式行为；
  LCOV/Go/Python 解析器和语义不变（共享 description 与 JSON 语法错误前缀调整）。

## 5. 交付结果

- 新 `packages/slh_adapters/lib/src/code/coverage_istanbul_json.dart`：
  `IstanbulCoverageFile`/`IstanbulCoverageSummary`/`looksLikeIstanbulCoverageJson`/
  `parseIstanbulCoverageJson`；顶层按文件 map；每文件 statementMap/s 严格解析，
  branchMap/b 成对且计数校验；区间合并（相邻也合并）计算 linesFound/linesHit，
  `_uncoveredLineSample` 区间差集最多12行；≤5000文件；路径脱敏同前几格式。
- `workspace_read_only_tools.dart`：JSON 首非空 `{`/`[` 先 `jsonDecode`，失败
  `Invalid JSON coverage report: not valid JSON...`；`looksLikeIstanbulCoverageJson`
  为真走 Istanbul parser/output（`Invalid Istanbul coverage JSON report:`），否则
  原 coverage.py 分支（前缀不变）；Istanbul output 与 Python 类似但 line coverage
  来自 statementMap/s（`statements` 不展示，显示 `lines`），branch 来自 branchMap/b。
  描述改为四格式（LCOV/Go/coverage.py JSON/Istanbul coverage-final.json）。
- `coverage_summary_test.dart`：原 `{not-json` 从 Python 用例列表拆出，断言通用
  `Invalid JSON coverage report` + `not valid JSON`；新增 1 个 Istanbul 测试：
  jsonEncode 多文件 fixture（lib/good.js、lib/partial.js、/outside/generated.js），
  断言 header、report/hash、format、files 3、`line coverage: 6/10 (60.0%)`、
  `branch coverage: 1/4 (25.0%)`，good `lines 2/5 (40.0%), branches 1/2 (50.0%);
  uncovered_lines=2,3,4`、partial `lines 3/4 (75.0%), branches 0/2 (0.0%);
  uncovered_lines=14`、outside `generated.js [outside workspace]` 与 100.0%；
  报告字节不变；9 个非法结构（statementMap 非对象、s 非对象、start 非对象、
  start 缺行、line bounds、负 hit、b 非对象、branch counts 缺失、负 branch count）
  全部失败。
- 全量门禁：**299 测试通过**（domain43/contracts2/adapters202/UI29/app23）、
  格式 135、架构 71、`flutter analyze` 无问题、Windows Release 成功；无新依赖。
- 文档：README（总览、工具说明、覆盖率小节加 Istanbul）、AGENTS（LH-87 bullet
  与基线）、roadmap、architecture、quality §4.113。
- 本地提交（未 push/tag）：`<LH87_FEAT_HASH>` —
  `feat: support Istanbul coverage JSON in coverage summary`；随后
  `docs: close LH-87 Istanbul coverage JSON batch`。

## 6. 未验证与后续

- 未用真实 Jest/nyc/Vitest 或其他工具链生成 Istanbul coverage-final.json；测试是
  与真实格式一致的 JSON fixture，验证解析/区间/分支/脱敏/畸形边界。未验证真实
  工具生成的其他字段/版本差异；未证明覆盖率即测试正确性。
- 不支持函数覆盖、V8 raw coverage、Istanbul HTML/summary JSON/其他 JSON；C4 受控
  输入仍等待用户确认。
