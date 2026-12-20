# LH-46 编程助手长程任务卡：code_signature_help 签名帮助

> 状态：**已完成（2026-12-20）**。承接多语言 LSP 只读工具与 `_codeNavigation`
> 校验/hash/预算约定；用户授权长程目标自动排期。本卡新增只读
> `code_signature_help`（真实 `textDocument/signatureHelp`），帮助模型在调用点
> 读取参数标签与文档，不写代码/不执行。

## 1. 目标

1. `language_server_client.dart` 增 `LspSignatureParameter` / `LspSignature` /
   `LspSignatureHelp` 与 `readSignatureHelp`：capability `signatureHelpProvider`、
   `textDocument/signatureHelp`；解析 signatures（label、documentation、
   parameters label 字符串或 UTF-16 `[start,end]` 偏移回子串、documentation）；
   activeSignature 默认 0、activeParameter int?；null→null；错误形状抛 LspException。
2. 只读工具面增 `code_signature_help`（readOnly、12000；path/line/column 必填 +
   max_items 1..100 默认5 + timeout_ms 1000..60000），仅 edit 工具面暴露；
   description 约610 字符。
3. `codeSignatureHelp` 复用既有路径/行列/UTF-8/server 校验；输出 source SHA-256、
   active_signature/active_parameter、有界 signature/parameter/documentation
   文本与 Summary/Truncated；无结果输出明确 No signature help；不写文件/不改 hash。
4. **证据/收尾**：真实 Dart LSP fixture `print(shape.area())`：`print` 返回
   signature/参数/文档/active 索引，`area()` 返回无参签名，main 返回无帮助；
   新真实测试、旧工具回归、全量门禁/文档。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-46.1 | model + readSignatureHelp | capability 门；signature/param/documentation/active 解析；null/非对象错误 | **已完成** |
| LH-46.2 | tool + bounded output | edit-only；校验一致；hash/active 标记/文档/截断/无结果/≤12000 | **已完成** |
| LH-46.3 | 真实证据 | Dart LSP 真 run：print/area/main；旧 definition/references/implementation/typeDefinition/validation 保持 | **已完成** |
| LH-46.4 | 收尾 | 任务卡/quality/README/AGENTS/roadmap/architecture、全量门禁、本地 commit、干净树 | **已完成** |

## 3. 明确不做

- 不自动插入参数/不改文件/不写 WorkspaceEdit/不运行项目代码；不改其它导航
  工具语义；不新增依赖/ADR/常驻 server/prompt 资产。
- 不处理 trigger_character/retrigger/自动触发；只响应显式位置查询；未声明
  signatureHelpProvider 的 server 按能力门 error，不伪造签名。

## 4. 成本/风险/回滚

- R1：新增 tool description 610 字符 + 复用四参数 schema；仅在既有只读工具面
  多一个显式调用点帮助工具，减少猜参数名/顺序；无新依赖/常驻 prompt。
- 风险：不同 LSP 签名结构/doc 类型多样，解析对非对象/非字符串 label 抛错；
  参数 offset 只做 UTF-16 截取；其它内置 server/平台未实测；回滚 revert
  feature commit，旧工具不变。

## 5. 交付结果

- **已落地**：`language_server_client.dart` 新增 `LspSignatureParameter`/
  `LspSignature`/`LspSignatureHelp`/`_parseSignatureHelp`/`readSignatureHelp`
  （capability signatureHelpProvider、textDocument/signatureHelp；
  documentation→文本、参数标签字符串或 UTF-16 `[start,end]` 子串、
  activeSignature 默认0/activeParameter int?；null→null）。只读工具面
  `code_signature_help`（readOnly、12000；path/line/column + max_items 1..100
  默认5 + timeout_ms 1000..60000）；复用校验/安全输出；active 标记、文档单行
  裁剪、Summary/Truncated、无帮助消息、总输出≤12000；不写文件/不改 hash。
  tool description 610 字符；无新依赖/ADR。
- **证据**：`code_navigation_test.dart` 新增1测试→**235 测试**
  （domain38/contracts2/adapters151/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可）：真实 Dart LSP fixture
  `print(shape.area())`：line17 col9 → active_signature0/active_parameter0、
  `signature[0] (active): print(Object? object)`、`parameter[0] (active): Object?
  object`、documentation 含 Prints an object to the console、Summary1 of1、source
  sha256、无绝对路径；line17 col20 → active `area()`；line15 col6 main → No
  signature help found。validation 测试含新工具；旧定义/引用/实现/类型/超时测试
  通过。ignored `.local/probe_code_signature_help.dart` 对 `.local/lh44_probe/dart`
  复验；探针/fixture 未入库。
- **限制/未验证**：只真实测 Dart analyzer；其它内置/自定义 server/平台未逐一
  验证；只处理顶层 activeParameter、无 trigger_character/retrigger；参数偏移
  仅 UTF-16 截取；文档经既有 markup→文本归一化。
- **本地提交（未 push/tag）**：`5a5d0d9` — `feat: add code_signature_help LSP
  tool`；本卡收尾文档另见随后 `docs: close LH-46 ...` 提交。
