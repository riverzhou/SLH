# LH-49 编程助手长程任务卡：code_document_highlights 局部符号高亮

> 状态：**已完成（2026-12-20）**。承接多语言 LSP 只读工具；用户授权长程目标
> 自动排期。本卡新增只读 `code_document_highlights`，在单个文件内显示同一符号
> 的出现范围及 text/read/write 类别；不写文件/不运行代码/不改 observed hash。

## 1. 目标

1. `language_server_client.dart` 增 `LspDocumentHighlight`（start/end/kind）与
   `readDocumentHighlights`：capability `documentHighlightProvider`、
   `textDocument/documentHighlight`；range 复用 `_positionFields`；null→空列表，
   非 list/非 object 抛 LspException；kind 缺省/非 int→0。
2. 只读工具面增 `code_document_highlights`（readOnly、12000；path/line/column
   必填 + max_items 1..100 默认50 + timeout_ms 1000..60000）；description 552
   字符；仅 edit 工具面暴露；复用路径/UTF-8/行列/server 校验。
3. 输出：server 头/source/sha256；每高亮 `kind=text|read|write|unknown` + 1-based
   range；Summary/Truncated；无高亮明确消息；不输出绝对路径；不写文件/不改 hash。
4. **证据/收尾**：真实 Dart LSP fixture area/shape 查询得到 write/read kinds 与
   ranges；max_items=1 截断；新自动测试、validation 循环、旧工具回归、全量门禁
   与文档。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-49.1 | model + readDocumentHighlights | capability 门；range/kind 解析；null/错误形状 | **已完成** |
| LH-49.2 | tool + bounded output | edit-only；validation；kind/range/hash/summary/truncated/≤12000 | **已完成** |
| LH-49.3 | 真实证据 | Dart area 4 highlights（3 write +1 read）、shape 2、max_items1；旧测试保持 | **已完成** |
| LH-49.4 | 收尾 | 任务卡/quality/README/AGENTS/roadmap/architecture、全量门禁、本地 commit、干净树 | **已完成** |

## 3. 明确不做

- 不跨文件（对照 code_references）、不修改 WorkspaceEdit/不写文件/不运行项目
  代码；不改其它导航工具语义；不新增依赖/ADR/常驻 server/prompt 资产。
- 其它 server 若未声明 documentHighlightProvider 按能力门 error；不伪造高亮。

## 4. 成本/风险/回滚

- R1：新增 tool description 552 字符 + 复用四参数 schema；在已有 LSP 只读工具面
  增加局部出现/读写语义，帮助精准小范围重构；无新依赖/常驻 prompt。
- 风险：高亮由 LSP 提供，单文件 only；kind 由 server 决定，缺失为 unknown；
  只真实测 Dart analyzer；回滚 revert feature commit，旧工具不变。

## 5. 交付结果

- **已落地**：`language_server_client.dart` 增 `LspDocumentHighlight`/
  `readDocumentHighlights`（capability documentHighlightProvider；真实
  textDocument/documentHighlight；range/kind 解析；null→空列表；错误形状抛
  LspException）。只读工具面 `code_document_highlights`（readOnly/12000；
  path/line/column + max_items 1..100 default50 + timeout_ms 1000..60000）；
  复用路径/UTF-8/行列/server 校验；输出 kind=text/read/write/unknown、1-based
  range、source SHA-256、Summary/Truncated；不写文件/不改 observed hash。
  tool description 552 字符；无新依赖/ADR。
- **证据**：`code_navigation_test.dart` 新增1测试→**239 测试**
  （domain38/contracts2/adapters155/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可）：真实 Dart LSP fixture：
  query area line2 col10 → `Dart document highlights (LSP
  textDocument/documentHighlight ...`、source sha256、write range2:10-2:14、
  7:10-7:14、12:10-12:14、read17:15-17:19、Summary4 shown of4、无绝对路径；
  query shape line16 col16 → write16:15-16:20、read17:9-17:14、Summary2 of2；
  max_items=1 → Summary1 shown of4 + Truncated 且仅1条 highlight；validation
  循环包含新工具；旧导航/实现/类型/签名/调用层级/验证/超时保持通过。ignored
  `.local/probe_code_document_highlights.dart` 对 `.local/lh44_probe/dart` 复验；
  fixture/探针未入库。
- **限制/未验证**：仅真实测 Dart analyzer；其它 server/平台未验证，未声明
  documentHighlightProvider 按能力门 error；只单文件；kind 缺失为 unknown；
  不替代跨文件 references 或动态分析。
- **本地提交（未 push/tag）**：`406a9d3` — `feat: add code_document_highlights
  LSP navigation`；本卡收尾文档另见随后 `docs: close LH-49 ...` 提交。
