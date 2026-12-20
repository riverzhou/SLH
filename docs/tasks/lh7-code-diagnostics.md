# LH-7 编程助手长程任务卡：真实 Dart/Flutter 诊断与文件版本关联

> 状态：**已完成（2026-12-20）**。LH-7 是 C5「Code intelligence」的第一个独立小步：
> 先把「改前/改后的真实静态诊断」做成可调用、可验证、可回溯的工具，再做符号/
> 定义/引用等更重的 LSP 能力；不把这一步冒充完整 LSP。

## 1. 阶段目标

让编程助手在真实 Dart/Flutter 仓库里能：
1. 调用**真实 Dart analyzer**（`dart analyze --format machine`），得到结构化的
   ERROR/WARNING/INFO（code、文件、行、列、长度、消息），而不是靠猜或只看
   `run_check` 的未结构化尾部；
2. 把诊断与**分析时刻的文件 SHA-256**绑在一起：修改后重新诊断即可知道报告是否
   过期，不修改文件、不绕过 read-before-edit；
3. 结果严格有界（路径数量、严重级别、条数、消息长度、总字符、时间）；
   缺 Dart/Flutter SDK、坏路径、超时、解析失败都诚实地 error；
4. 只在 edit 工具面暴露（C1 只读工具面不变），无新依赖、无新 prompt 资产；
   工具描述/schema 承担指引，并把新增的每请求 schema 成本记录在 quality/R1。

## 2. 不在本批

- 符号大纲、go-to-definition、find-references、rename、自动修复、自动运行代码；
- JS/TS/Python/Rust/Go 诊断（真实 analyzer 语言支持不同；以后各自单独验证）；
- 调用 `flutter analyze` 专有输出、后台常驻 LSP server、文件监听；
- 修改 prompt 资产/改变审批或编辑权限；不做 C4 输入自动化。

## 3. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-7.1 | `resolveDartExecutable`（显式 override / SLH_DART_PATH / 当前 dart / SDK 探测）+ `code_diagnostics` 工具 | 真实临时 Dart 包：合法文件无诊断；坏语法产生真实 ERROR 行；warning/info 级别过滤；`paths` 限定文件/目录；相对路径 `file:line:col` + code + message；每个报告文件 sha256；`max_items` 截断注记；大输出有界；`dart analyze` exit 3 仍为正常诊断而非工具失败；未知/越界路径、缺 dart 可执行文件、超时明确 error | **已完成** |
| LH-7.2 | 真实回归测试 + 暴露面/成本 | 新测试覆盖上述全部；确认 readonly 工具面不含它、edit/CLI 包含；真实 `dart analyze --format machine` smoke 不 mock；缺 `dartPath` 指导；输出不含绝对主机路径；无代码写入；全量门保持/超过基线；记录 schema 字符增量 | **已完成** |
| LH-7.3 | 收尾 | quality §4.34、README/AGENTS/roadmap（以及必要的 architecture/quality 历史注记）同步；本地 commits；工作树干净；无新依赖/许可变化；不 push/tag | **已完成** |

## 4. 验收边界/安全

- 只读：不写工作区、不改 `_observedHashes`（不能因为诊断绕过 read_file 才能 edit
  的约束）、不执行被分析的 Dart 代码。
- 路径先经 `_canonicalExisting`（workspace containment + symlink 防逃逸）；
  `dart analyze` 目标用工作区相对路径/规范路径，输出不泄露主机绝对路径。
- 超时终止 analyzer 进程；不把超时/启动失败/非诊断 exit 误报成“无问题”；
  `dart analyze` 因有诊断返回的非零 exit 仍是成功的诊断结果（isError=false）。
- 结果不限制造假：达到 `max_items` 必须写 truncated 注记；每个消息单行并截断；
  文件版本 hash 是分析后当前字节的 SHA-256，并在文本中说明修改后需重新诊断。
- 不改 prompt 资产；`code_diagnostics` 的 description/schema 计入 edit 工具面
  常驻成本（如实记录，不写零 token）。

## 5. 后续候选（本批不自动开始）

- LH-8：Dart 符号 outline / definitions / references（需要真实 LSP/analyzer 协议，
  单独 ADR/任务卡与成本验证）；
- LH-9：worktree/候选比较（只隔离，不自动 merge/commit/push）；
- 其它候选各自按 roadmap C5 的门确认；C4 输入自动化仍需 ADR 与用户确认。

## 6. 交付结果（2026-12-20）

- 本地 commit（未 push/tag）：`6b92368` — `feat: add real Dart diagnostics
  with file version hashes`；本收尾文档见所在提交。
- 新增 edit 工具面只读 `code_diagnostics`（readonly 工具面不暴露）：
  `dart analyze --format machine` 真实 analyzer；输入 `paths`（≤20，默认根；
  `_canonicalExisting` containment/symlink 校验）、`min_severity`
  error|warning|info（默认 warning）、`max_items` 1–100（默认 50）、
  `timeout_ms` 1000–120000（默认 60000）。输出真实 `SEVERITY path:line:col
  [CODE] message`、有界摘要/截断注记、每个显示文件分析时 SHA-256、stderr 摘要、
  analyzer exit code 与耗时；整段严格 ≤20000 字符（同时修正 `_clipBashOutput`
  加省略注记后可能超 maxChars 的问题）。
- `resolveDartExecutable`：显式 `dartPath`/`SLH_DART_PATH`、当前
  `Platform.resolvedExecutable`=dart、Windows Flutter SDK cache/PATH/where dart
  推导；找不到返回 null → 工具明确 “Dart executable not found … set
  SLH_DART_PATH”。`createCodingWorkspaceTools` 增可选 `dartPath` 参数；无新依赖。
- 安全/只读：不写文件、不创建 `.dart_tool`、不修改 `_observedHashes`；测试确认
  诊断后直接 edit_file 仍因未 read_file 被拒绝；执行超时 kill；exit 3 是真实
  诊断成功（isError=false）；无诊断+exit≠0、坏输入、越界、缺 Dart 是 error。
- 测试：新 `test/code/code_diagnostics_test.dart` 3 个真实 analyzer（不 mock）
  用例（含最长 20000 字符截断、真实错误/warning 过滤、路径/级别/hash/不写文件/
  修好重诊断/缺 SDK/慢 .bat 超时）。全量 **166 测试通过**（domain 38、contracts
  2、adapters 82、UI 26、app 18；adapters +3）、格式 100 文件 0 待改、架构 59
  文件 0 违规、`flutter analyze` 无问题、`flutter build windows` Release 成功；
  无模型调用（0 tokens）。
- 成本：`code_diagnostics` 源码块约 +1358 字符进入 edit 工具面每请求 schema；
  非零 token（未用精确 tokenizer 测量）；无 prompt 资产/依赖/权限变化。
- 限制：仅 Dart/Flutter analyzer（非完整 LSP，无定义/引用/符号/重命名/自动修复）；
  每次调用重新分析无缓存；使用项目自身 analysis_options/SDK；分析时文件若被
  外部修改，hash 存在竞争需重跑；timeout 只杀直接 dart 进程；仅 Windows 11 实测。
