# LH-84 编程助手长程任务卡：只读 LCOV 覆盖率汇总工具

> 状态：**已完成（2026-12-21）**。本轮沿用编程助手长程目标授权；只读取
> workspace 内已有 LCOV 报告并汇总，不运行测试/覆盖率工具、不写文件、不扩大权限。

## 1. 目标

C3 覆盖 evidence/coverage 是当前明确未做项之一。不同语言工具链普遍能产生
标准 LCOV 文本报告（JavaScript/Python/Ruby/Go 等均可通过已有工具生成）。新增
语言无关、无新依赖的只读 `coverage_summary`：

1. 读取 workspace 内**已有** LCOV 报告（`path` 必须为 workspace-relative 文件），
   硬上限 2 MiB；拒绝目录/越界/符号链接逃出/非法 UTF-8/空报告/无 SF 记录。
2. 解析 `SF:`/`DA:`/`BRDA:`，按文件/line 去重并取最高 hit；忽略与覆盖无关的
   LCOV 元数据（`FN`/`FNDA`/`LF`/`BRF` 等）；格式错误明确 fail-closed。
3. 返回报告 SHA-256、总文件数、总行/分支 covered/found 与百分比，按行覆盖率
   最差优先列出有界文件摘要（`max_files` 1..100，默认20）；每文件最多展示
   12 个未覆盖行号（超出标 `(+N more)`）；总输出 ≤12000。
4. 不运行 `run_check`/coverage 工具、不打开 SF 引用的源文件、不写报告/源码。
   `SF` 路径仅作为展示标签；workspace 外绝对路径脱敏为
   `basename [outside workspace]`，不暴露 workspace 绝对路径。
5. 真实临时 LCOV 文件测试 + 非法/越界/超大/畸形拒绝；全量门禁/文档/commit。

## 2. 明确不做

- 不生成覆盖率、不安装/调用 coverage runner、不改变 `project_checks`/`run_check`
  或自动解析测试输出；不解析 Cobertura/XML、HTML、JSON 覆盖率、合并多报告或
  计算 diff coverage/change coverage/阈值 gate。
- 不读取/校验/哈希 SF 引用的源文件，不根据报告写任何文件、不改 `_observedHashes`；
  不做富文本/HTML 报告，不新增依赖或 native 库。
- 不把行/分支覆盖当测试正确性证明；百分比仅是已有报告内容的摘要。

## 3. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-84.1 | 有界 LCOV parser（新 `coverage_lcov.dart`） | SF/DA/BRDA 严格校验、去重、max hit、格式错误/无 SF fail-closed、外部路径脱敏、文件≤5000 | **已完成** |
| LH-84.2 | edit 工具面只读接入 | `coverage_summary(path,max_files)`、2MiB/UTF-8/containment 检查、最差优先排序/≤12 uncovered/12000 输出；readonly 集合不暴露 | **已完成** |
| LH-84.3 | 真实 LCOV 回归/门禁/文档 | 有效/重复记录/截断/脱敏/越界/畸形/超大/UTF-8 测试；全量 296 测试/build/docs/commit | **已完成** |

## 4. 成本、风险与回滚

- R1：新增 edit 工具面 `coverage_summary`（只读）description 573 ASCII 字符，
  schema 仅 path/max_files；约 143 token 的本地粗估（非 provider tokenizer），
  schema/工具只在 edit 工具面存在；无 prompt 资产/依赖/后台。收益：模型能在
  任意 LCOV 工具链产生报告后读取覆盖缺口与未覆盖行，指导补测，而不是只看退出码。
- 安全/隐私：路径 canonicalize+containment；只读报告（≤2MiB）不写 workspace/
  `_observedHashes`；SF 不打开，只作为有界文本；workspace 外路径仅 basename；
  不执行任何报告中的命令/内容；格式错误 fail-closed，不猜测/部分输出。
- 回滚：移除工具/parser/测试即可恢复；不影响任何既有工具。

## 5. 交付结果

- 新文件 `packages/slh_adapters/lib/src/code/coverage_lcov.dart`：
  `LcovFileCoverage`/`LcovCoverageSummary`/`parseLcovCoverage`；
  `maxLcovReportBytes=2*1024*1024`；最多5000个显示文件；解析 SF/DA/BRDA，
  行/分支 hit 取最大、按文件归并；空报告/无 SF/DA 在 SF 前/非法 DA 行/非法
  BRDA（字段数、taken、line/block/branch）/过多文件抛 FormatException；FN/
  FNDA/LF/BRF 等忽略；`SF` 为 workspace 内绝对路径时相对化，外部绝对/`..`
  脱敏为 `basename [outside workspace]`。
- `workspace_read_only_tools.dart`：导入 parser；edit 工具面注册 readOnly
  `coverage_summary`（path 必填、max_files 1..100默认20、≤12000）；catch
  `_canonicalExisting` containment、Not a file、>2MiB、UTF-8/FormatException
  全部明确 error；汇总 totals、最差行覆盖率优先排序、max_files 截断、每文件
  最多12 uncovered+more 计数；报告与源码不变。
- 新增 `coverage_summary_test.dart` 2 个测试：真实临时 LCOV 含重复 SF/DA/BRDA、
  `-` 分支、外部路径与 workspace 内绝对 SF 路径；绝对 SF 归一为
  `lib/abs.dart`，输出 totals 5/7 (71.4%) 行、2/4 (50.0%) 分支、files 5；最差
  文件 `generated.dart [outside workspace]`、`lib/a.dart` uncovered_lines=2、full
  100%，max_files=2 截断且源报告字节不变、目录只包含报告、readonly 集合不暴露；
  缺失路径/不存在/目录/`../outside`、无 SF/DA 在 SF 前/DA 行号0/非法 BRDA/
  BRDA 缺字段/非 UTF-8/>2MiB 全部 fail-closed。
- 全量门禁：**296 测试通过**（domain43/contracts2/adapters199/UI29/app23）、
  格式 132、架构 68、`flutter analyze` 无问题、Windows Release 成功；无新依赖。
- 文档：README/AGENTS/roadmap/architecture/quality §4.110。
- 本地提交（未 push/tag）：`<LH84_FEAT_HASH>` —
  `feat: add read-only LCOV coverage summary tool`；随后
  `docs: close LH-84 coverage summary batch`。

## 6. 未验证与后续

- 未接入/执行真实 JS/Python/Ruby 等 coverage runner 生成报告；测试使用真实 LCOV
  文本格式 fixture，验证解析/汇总/安全边界，不声称某个语言 coverage 已端到端。
- 不支持其他格式（Cobertura/HTML/Go raw profile）、阈值 gate、diff coverage、
  未覆盖函数/源码查看；这些留待后续任务卡。C4 输入决策仍等待用户选择。
