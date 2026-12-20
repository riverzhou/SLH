# LH-86 编程助手长程任务卡：coverage_summary 支持 coverage.py JSON

> 状态：**已完成（2026-12-21）**。本轮沿用编程助手长程目标授权；为既有只读
> `coverage_summary` 增加 Python `coverage.py json` 报告格式，仍不运行测试/覆盖率
> 工具、不写文件、不新增依赖/权限。

## 1. 目标

Python 的 coverage.py 常输出 `coverage.json`（statement/branch summary 和
missing lines），而非 LCOV。让 `coverage_summary` 按内容识别并只读汇总该格式：

1. 首个非空字符为 `{` 或 `[` 时按 JSON 处理，调用
   `parsePythonCoverageJson`；非法 JSON、顶层非对象、缺 `files` 对象、空 files、
   >5000 文件、文件值非对象、缺 `summary` 对象或数值字段非法均明确 fail-closed
   （`Invalid coverage.py JSON report: ...`）。不以 `.json` 扩展名猜测格式。
2. 每文件从 `summary` 严格读取 `num_statements`、`covered_lines`（int≥0，
   covered≤num_statements），可选 `num_branches`/`covered_branches`（默认0，
   covered_branches≤num_branches）；`missing_lines` 可选 List<int≥1>，去重排序后
   作为未覆盖行样本（最多 12 行，超出 `(+N more)`）。畸形类型 fail-closed。
3. 输出 Python coverage.py JSON 专用 header、报告路径/SHA-256、
   `format: coverage.py JSON`、files、总 `statement coverage`、
   `branch coverage`；按最差 statement 覆盖率排序文件，每文件显示
   statements/branches hit/found 与百分比及 uncovered_lines 样本；沿用
   max_files1..100默认20/总输出≤12000/报告≤2MiB/UTF-8/workspace containment。
4. 文件 key 仅展示标签：不打开/读取/哈希源文件；workspace 内绝对路径归一为相对，
   外部绝对/`..` 脱敏为 `basename [outside workspace]`。
5. 真实 `python -m coverage run --branch --source=. -m unittest ...` +
   `python -m coverage json -o coverage.json` 端到端验证；LCOV/Go 已有测试保持；
   全量门禁/文档/commit。

## 2. 明确不做

- `coverage_summary` 不运行 Python/coverage.py、不生成/合并报告、不写文件或改
  `_observedHashes`；不打开/哈希/校验 `coverage.json` 引用的 Python 源文件。
- 不解析除 coverage.py JSON 外其他 JSON（Istanbul/Jest/Cobertura 等），不支持
  HTML/XML/Go raw profile/语句细节/函数级 coverage/diff coverage/阈值 gate；
  不把 coverage.py JSON 的 statement 指标与 LCOV line/branch 混称。
- 不新增工具/schema 属性/依赖/提示资产；不改变 LCOV 现有行/分支语义、Go
  statement 语义、路径脱敏与大小/畸形 fail-closed 边界。

## 3. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-86.1 | 新 `coverage_python_json.dart` parser | JSON 类型/字段严格校验、≤5000文件、missing_lines 去重排序、路径脱敏、空/畸形 fail-closed | **已完成** |
| LH-86.2 | `coverage_summary` JSON 识别/输出 | 首非空 `{`/`[`→JSON；coverage.py header/statement+branch totals/最差排序/≤12 lines/截断/12000；仍只读 | **已完成** |
| LH-86.3 | 真实 Python + 非法 JSON 测试/门禁/文档 | 真实 `coverage run --branch` + `coverage json` 生成报告→输出/源报告字节不变；10 个非法 JSON 用例拒绝；298 测试/build/docs/commit | **已完成** |

## 4. 成本、风险与回滚

- R1：`coverage_summary` description 698→852 ASCII 字符（+154，约39 token 本地
  粗估、非 provider tokenizer），说明第三种格式与 statement/branch counts；无新
  工具/schema/依赖/prompt。收益：Python 项目可直接读取标准 coverage.py JSON
  的覆盖缺口，无需转换。
- 安全：仅读取 workspace 内已有报告；UTF-8/≤2MiB/containment/≤5000文件与输出
  上限；严格类型与范围检查，畸形 fail-closed；不执行任何报告内容/源文件；文件
  路径脱敏；不修改 workspace/`_observedHashes`；`coverage` 只在测试 fixture 中
  运行，生产工具不执行命令。
- 回滚：移除 parser/JSON 分支/描述/测试即回到 LH-85 的 LCOV+Go 行为；LCOV/Go
  测试与代码不变（仅 shared tool description 更新）。

## 5. 交付结果

- 新 `packages/slh_adapters/lib/src/code/coverage_python_json.dart`：
  `PythonCoverageFile`/`PythonCoverageSummary`/`parsePythonCoverageJson`；
  JSON decode FormatException 包装为 `not valid JSON: ...`；顶层须 Map；
  `files` 须非空 Map（≤5000）；每个 file value 须 Map 且有 summary Map；
  summary 的 num_statements/covered_lines 必填 int≥0 且 hit≤found，num_branches/
  covered_branches 可选（null→0）且 validated；missing_lines 为 null 或
  List<int≥1>，Set 去重排序；路径同 LCOV/Go 脱敏规则，不访问源文件。
- `workspace_read_only_tools.dart`：导入 parser；首非空 `{`/`[` 走 JSON 分支
  （先于 Go 的 `mode:` 与 LCOV 默认），错误前缀
  `Invalid coverage.py JSON report:`；生成 Python coverage.py JSON summary header、
  report/hash、format、files、statement/branch coverage、最差 statement 排序行
  （statements/branches hit/found %）+≤12 uncovered_lines；truncated/summary/
  12000 与既有格式一致；description 更新为三种格式。
- `coverage_summary_test.dart`：现有 4 个测试（含 Go 真实、LCOV 2）保持通过；
  在非法输入测试追加 10 个 JSON 用例（not-json、顶层数组、files空/值非对象/
  缺summary、num_statements 非 int、covered_lines>num_statements、
  covered_branches>num_branches、missing_lines 元素非 int/负/非 list）；新增 1 个
  真实 Python 测试（python+coverage.py 不可用则跳过；本机可用）：临时
  `calc.py`（add/classify/unused 分支）、`test_calc.py` unittest；
  `python -m coverage run --branch --source=. -m unittest test_calc.py` 与
  `python -m coverage json -o coverage.json` exit0；断言输出 Python header、
  report/hash、`format: coverage.py JSON`、files、statement/branch coverage、
  calc.py、statements、uncovered_lines、非100%、≤12000；源文件与报告字节不变。
- 全量门禁：**298 测试通过**（domain43/contracts2/adapters201/UI29/app23）、
  格式 134、架构 70、`flutter analyze` 无问题、Windows Release 成功；无新依赖。
- 文档：README（总览、工具说明、覆盖率小节加 Python）、AGENTS（LH-86 bullet
  与基线）、roadmap、architecture、quality §4.112。
- 本地提交（未 push/tag）：`<LH86_FEAT_HASH>` —
  `feat: support coverage.py JSON in coverage summary`；随后
  `docs: close LH-86 Python coverage JSON batch`。

## 6. 未验证与后续

- Python 端到端仅在本机 Windows + 已安装 coverage.py 7.16.1 的临时 module 上
  运行一次；未验证其他 Python/coverage.py 版本/OS；只在有 `python` 命令时运行，
  缺失则测试跳过。
- 仅 coverage.py JSON 的 statement/branch 摘要与 missing_lines 样本；未验证
  Istanbul/JS 或其他 JSON、未支持 HTML/XML；C4 受控输入仍等待用户确认。
