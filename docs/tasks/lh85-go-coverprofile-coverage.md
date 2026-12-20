# LH-85 编程助手长程任务卡：coverage_summary 支持 Go coverprofile

> 状态：**已完成（2026-12-21）**。本轮沿用编程助手长程目标授权；为既有只读
> `coverage_summary` 增加 Go `go test -coverprofile` 文本格式支持，仍不运行测试、
> 不写文件、不新增依赖/权限。

## 1. 目标

LH-84 的 `coverage_summary` 只支持 LCOV；Go 的 `go test -coverprofile` 是另一类
常见、标准、纯文本的 statement coverage 报告。本步让同一只读工具按内容识别并
汇总 Go coverprofile：

1. 首条非空行以 `mode:` 开头时按 Go coverprofile 解析，支持
   `set`/`count`/`atomic`；否则保持 LCOV 解析。
2. 严格解析每块 `name.go:startLine.startCol,endLine.endCol numStmt count`：
   mode 非法、块畸形、bounds/numStmt/count 非法、空 profile（无块）或超过5000
   文件均明确 fail-closed；忽略空行；同一文件相同块范围去重，避免重复计数。
3. 输出 `format: go coverprofile (mode: ...)`、报告 SHA-256、文件数、总
   `statement coverage: hit/found (%)`；按最差 statement 覆盖率优先列出文件，
   每文件最多 8 个 `uncovered_blocks=startLine.startCol-endLine.endCol`（超出
   `(+N more)`），仍受 `max_files`1..100默认20/输出≤12000 约束。
4. Go 文件路径只是展示标签：不打开/校验引用的源文件；workspace 内绝对路径
   归一为相对路径，外部绝对/`..` 脱敏为 `basename [outside workspace]`；
   报告读取仍限 workspace 内文件、≤2MiB、UTF-8。
5. 真实 `go test -coverprofile` fixture（含未覆盖函数）端到端验证；已有 LCOV
   测试/行为不变；全量门禁/文档/commit。

## 2. 明确不做

- `coverage_summary` 不运行 `go test`/coverage 工具、不生成报告、不写文件或修改
  `_observedHashes`；不读取/哈希 profile 引用的 Go 源文件。
- 不把 statement coverage 冒充 line/branch coverage；输出明确标注
  `statement coverage`；不解析 Cobertura/XML/HTML、`go tool cover -html`、
  函数级 HTML、diff coverage、阈值 gate 或合并报告。
- 不新增工具/schema 属性/依赖/提示资产；不改 LCOV 的分支/行语义；不改变
  workspace 外路径脱敏与大小/畸形 fail-closed 边界。

## 3. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-85.1 | 新 `coverage_go_profile.dart` parser | mode 严格、块 regex/边界/statements/count 校验、文件去重/上限5000、空/畸形 fail-closed、路径脱敏 | **已完成** |
| LH-85.2 | `coverage_summary` 格式识别/输出 | 首非空行 `mode:`→Go，否则 LCOV；statement totals/最差排序/≤8 blocks/截断/12000；仍只读 | **已完成** |
| LH-85.3 | 真实 Go + 畸形测试/门禁/文档 | 真实 `go test -coverprofile` 含未覆盖函数→报告/stats/未覆盖块/文件不变；6 个 Go 非法 profile 拒绝；297 测试/build/docs/commit | **已完成** |

## 4. 成本、风险与回滚

- R1：`coverage_summary` description 573→698 ASCII 字符（+125，约31 token 本地
  粗估、非 provider tokenizer），明确 LCOV 行/分支与 Go statements 两种格式；
  无新工具/schema/依赖/prompt。收益：Go（及兼容该文本格式）项目可以直接查看
  标准 coverprofile 的覆盖缺口，无需额外依赖或转换脚本。
- 安全：仅读取 workspace 内已有报告（canonical/containment/≤2MiB/UTF-8）；Go
  profile 只按正则解析数字/块，不打开文件、不执行 profile 内容；畸形 fail-closed；
  排序/输出/脱敏与 LCOV 相同预算；`go test` 只出现在测试 fixture 中，生产工具
  不执行任何命令。
- 回滚：移除 Go parser/识别分支/描述/测试便恢复 LH-84 的 LCOV-only 行为。

## 5. 交付结果

- 新 `packages/slh_adapters/lib/src/code/coverage_go_profile.dart`：
  `GoCoverageFile`/`GoCoverageSummary`/`parseGoCoverprofile`；首条非空行必须
  `mode: set|count|atomic`；块格式 `(.+):line.col,line.col numStmt count`，
  line≥1/col≥1、endLine≥startLine（同线 endCol≥startCol）、numStmt≥1、count≥0；
  同一文件相同 range 去重；最多5000文件；无块/空/模式非法/块非法抛
  FormatException；路径脱敏规则同 LCOV。
- `workspace_read_only_tools.dart`：首非空行以 `mode:` 开头则调用
  `parseGoCoverprofile`，错误 `Invalid Go coverage profile: ...`；输出
  `Go coverage summary (read-only; no tests or coverage command was run):`、
  report/哈希、`format: go coverprofile (mode: ...)`、`files`、
  `statement coverage: hit/found (pct)`、最差 statement 优先文件行、
  `statements hit/found (pct)` 与 `uncovered_blocks` ≤8；截断/summary/12000
  与 LCOV 相同；错误文案泛化为 Coverage report。
- `coverage_summary_test.dart` 现有 LCOV 两个测试保持通过；第二个测试追加 6 个
  Go 非法 profile（mode 非法、无块、畸形块、startLine=0、endLine<startLine、
  负 count）；新增 1 个真实 `go test -coverprofile=coverage.out ./...` 测试
  （Go 不可用则跳过；本机 Go 可用）：生成临时 Go module（Add 有测试、Unused
  未调用），断言 exit0、报告存在；`coverage_summary` 输出 Go header、
  `format: go coverprofile (mode: set)`、files 1、statement coverage、calc.go、
  uncovered_blocks、非100%、≤12000；源文件与报告字节均不变。
- 全量门禁：**297 测试通过**（domain43/contracts2/adapters200/UI29/app23）、
  格式 133、架构 69、`flutter analyze` 无问题、Windows Release 成功；无新依赖。
- 文档：README（总览、工具说明、覆盖率小节改 LCOV+Go）、AGENTS（LH-85 bullet
  与基线）、roadmap、architecture、quality §4.111。
- 本地提交（未 push/tag）：`<LH85_FEAT_HASH>` —
  `feat: support Go coverprofile in coverage summary`；随后
  `docs: close LH-85 Go coverprofile batch`。

## 6. 未验证与后续

- Go 端到端仅在本机 Windows + 已安装 Go 的临时 module 上运行一次；未验证其他
  Go 版本/OS；未生成/解析其他格式。
- 不对 statement 覆盖率设阈值或证明测试正确性；未覆盖函数级报告，仅 block
  范围样本；C4 受控输入仍等待用户确认。
