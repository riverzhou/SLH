# LH-93 编程助手长程任务卡：coverage_summary 支持 Cobertura XML

> 状态：**已完成（2026-12-21）**。本轮沿用编程助手长程目标授权；为只读
> `coverage_summary` 增加 Cobertura XML 格式（行 hits 与 condition-coverage 分支
> counts），不新增依赖、不执行/写任何文件。

## 1. 目标与范围

许多语言覆盖率工具输出 Cobertura XML（Python `coverage xml`、Java Cobertura/
JaCoCo 转换、.NET coverlet 等）。在无 XML 依赖、无 DTD/实体解析的前提下，用
受限扫描器读取 `<coverage>/<class filename>/<line>` 摘要：

1. 首非空字符 `<` 时按 Cobertura XML 解析（`coverage_cobertura_xml.dart`）。
2. 安全 XML 扫描：允许 XML declaration、注释、CDATA；拒绝 `<!DOCTYPE`/`<!ENTITY`
   等 DTD 声明；标签/属性必须合法引号/实体（`&amp;` 等内置5种与数字字符引用），
   未知实体、重复属性、未闭合/错配标签、嵌套>64、`<` 出现在属性值内均
   fail-closed；只读 tags/attrs，不访问外部实体/URL/文件。
3. 提取 `<class filename="...">` 下的 `<line number="N" hits="H"
   [condition-coverage="P% (hit/found)"]/>`：
   - filename 非空、number int≥1、hits int≥0，否则 fail-closed；
   - 每个文件行 hits 取最大去重；未覆盖行样本按行号排序；
   - condition-coverage 只在出现时解析，格式 `P% (hit/found)` 且 0≤hit≤found，
     畸形/负/超出均 fail-closed；每个文件同一行只取一个 branch 统计（避免重复
     class 重复计数）；
   - 需要至少一个 `<coverage>` 根与一个 class；`<line>` 必须在 class 内；
   - 其他元素/属性（methods/sources/packages 等）忽略但必须标签平衡；
   - 路径仅展示标签，同前格式：workspace 内绝对相对化、外部/`..` 脱敏；
     绝不打开/读取引用源文件。
4. 输出：
   - `Cobertura XML coverage summary (read-only; no tests or coverage command was run):`
   - report/报告 SHA-256、`format: cobertura XML`、files；
   - 总 line coverage（hits>0 行 / 行总数）与 branch coverage（condition-coverage
     hit/found 累加）；
   - 按最差 line 覆盖率排序文件行（lines/branches hit/found+百分比）+
     ≤12 uncovered_lines，max_files/Truncated/Summary/≤12000 同前；
   - 仍 ≤8MiB、UTF-8、BOM、max_files1..100默认20、workspace containment。
5. 真实 `python -m coverage xml -o coverage.xml` 端到端（复用真实 unittest 分支
   覆盖 fixture）：成功含 calc.py、行/分支、uncovered_lines；源与 XML bytes 不变。
6. 现有非法输入测试追加 11 个 XML 畸形用例 + 一个 `&amp;` 文件名成功用例；原有
   LCOV/Go/Python JSON/Istanbul/BOM 测试保持。
7. 全量门禁/文档/commit。

## 2. 明确不做

- 不引入 xml 包/新依赖；不实现通用 XML/XPath、DTD/ENTITY/外部实体、命名空间
  语义、schema validation、XLS/HTML 报告。
- 不执行/生成覆盖率报告（仅测试 fixture 用 Python coverage 生成），不写文件/
  不改 `_observedHashes`；不打开 filename 源文件、不访问 URL。
- 不支持所有 Cobertura 变体字段：只 line hits/condition-coverage；不解析
  line-rate/branch-rate 根属性、方法/类级覆盖、complexity、sources 路径重写；
  没有 condition-coverage 的 branch 不推断，branch 显示 0/0 (n/a)。
- 不改其它格式语义、schema/schema 属性/description 以外工具行为；无新工具/
  prompt/参数。

## 3. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-93.1 | 新 `coverage_cobertura_xml.dart` | 受限 XML 扫描且 DTD/实体/失衡 fail-closed；class filename/line 属性校验、行 hits 最大值、condition-coverage 解析/去重、路径脱敏 | **已完成** |
| LH-93.2 | coverageSummary XML 分支/输出/description | `<` 分派、Cobertura header/format/totals/排序/≤12 uncovered/截断/12000；≤8MiB等沿用 | **已完成** |
| LH-93.3 | 真实 coverage xml + 畸形测试/门禁/文档 | 真实 Python XML 成功、源/报告 bytes不变；11 个畸形用例 + &amp; 成功；302 测试（adapters205）、format136、arch72、analyze/Release；quality §4.119 | **已完成** |

## 4. 成本、风险与回滚

- R1：`coverage_summary` description 1045→1214 ASCII 字符（+169，约42 token
  本地粗估、非 provider tokenizer），说明第五种格式与 line/condition-coverage
  语义；无新工具/schema 属性/依赖/prompt。
- 安全：无外部 XML 解析依赖，不展开实体/DTD/网络；扫描器限制嵌套64、拒绝注释/
  CDATA 未闭合；不访问 filename 指向的文件；报告≤8MiB；畸形 fail-closed；只读
  UTF-8/BOM/containment/输出预算不变；行/分支计数严格校验，避免格式错误当覆盖。
- 回滚：移除 parser/`<` 分支/description/测试即恢复无 Cobertura 支持；不会影响
  其他格式或 read_file/其他工具。

## 5. 交付结果

- 新 `packages/slh_adapters/lib/src/code/coverage_cobertura_xml.dart`：
  `CoberturaFileCoverage`/`CoberturaCoverageSummary`/`parseCoberturaXml`；手写
  有界 XML 标签/属性扫描（comments/CDATA/PI跳过，`<!` DTD拒绝，name/attr/
  entities/嵌套/错配校验），只处理 coverage root、class filename、line
  number/hits/condition-coverage；`_displayCoberturaSource` 路径脱敏；文件行
  hits max 合并、branch 行 `(hit,found)` max 合并；未覆盖行排序；无 class 报错。
- `workspace_read_only_tools.dart`：import parser；首非空 `<` 时解析/构造
  Cobertura 输出（与 LCOV 相同的排序/样本/预算）；错误
  `Invalid Cobertura XML report: ...`；description 更新为五格式。
- `coverage_summary_test.dart`：真实 Python 测试改名/扩展为
  `coverage_summary reads real coverage.py JSON and Cobertura XML reports`：
  生成 coverage.xml 后断言 Cobertura header/report/hash/format/files/line &
  branch coverage/calc.py/lines/uncovered_lines/非100%/≤12000、源与 XML bytes
  不变；非法输入测试追加 11 个 XML 用例（空 class、缺 filename、number0、负
  hits、畸形 condition、hit>found、line 在 class 外、DOCTYPE、非 coverage root、
  错配标签、未知实体）与 `filename="lib/a&amp;b.py"` 成功（line1/1、显示
  `lib/a&b.py`）。原 6 个 coverage 测试全部通过。
- 全量门禁：**302 测试通过**（domain43/contracts2/adapters205/UI29/app23）、
  格式 136、架构 72、`flutter analyze` 无问题、Windows Release 成功；无新依赖。
- 文档：README/AGENTS/roadmap/architecture/quality §4.119。
- 本地提交（未 push/tag）：`<LH93_FEAT_HASH>` —
  `feat: support Cobertura XML in coverage summary`；随后
  `docs: close LH-93 Cobertura XML batch`。

## 6. 未验证与后续

- 仅真实 Python coverage.py XML（本机 7.16.1）验证；未用 Java/.NET/Ruby 等
  Cobertura 输出、不同版本/命名空间/无 condition-coverage 变体验证；无通用 XML
  schema 校验/外部实体支持；未测内存峰值/其他平台；C4 仍等待确认。
