# LH-83 编程助手长程任务卡：code_completion 的只读 completionItem/resolve

> 状态：**已完成（2026-12-21）**。本轮沿用编程助手长程目标授权；只读补齐补全
> 项的文档与额外编辑计数，不应用/插入任何文本，不增加权限或依赖。

## 1. 目标

LSP `CompletionItem` 可延迟提供 documentation/detail/additionalTextEdits，需
`completionItem/resolve`。当前 `code_completion` 不声明 resolveSupport，且
`LspCompletionItem` 丢弃 documentation/additionalTextEdits，因此显示不完整。补齐：

1. 非 Dart `initializeSession` 的 `completionItem` 能力增加
   `resolveSupport.properties:['documentation','detail','additionalTextEdits']`。
2. `LspCompletionItem` 严格解析 `documentation`（string 或 MarkupContent.value，
   其他类型 fail-closed）与 `additionalTextEdits`（null 或数组，否则 fail-closed），
   保存文本与编辑数量，不保存/输出 edit 内容。
3. `readCompletion(maxResolutions)` 仅在 `completionProvider` 为对象且
   `resolveProvider:true` 时，按返回顺序对前 `maxItems` 个项发只读
   `completionItem/resolve`；结果必须为 Map，否则 fail-closed；无 provider/
   maxResolutions<=0 不请求。
4. `code_completion` 输出 `documentation=` 与 `additional_edits=N`（仅在存在时），
   仍只预览、不插入/编辑，永不输出 data/额外编辑文本；原 label/kind/detail/
   insertText/preselect 字段保持。
5. fake LSP 覆盖 resolve 成功/无 provider/畸形，全量门禁/文档/commit。

## 2. 明确不做

- 不应用补全项/额外文本编辑、不修改文件/`_observedHashes`、不执行任何代码；
  不输出 data 或 additionalTextEdits 的 range/newText。
- 不新增工具/schema 属性/依赖/命令来源/自动安装/常驻 server；不改 Dart 的
  documentSymbol barrier；未给 provider 的原有行为不变。
- 不实现超过 max_items 的 resolve、重试、并行 resolve 或文档渲染为 Markdown
  富文本（单行裁剪纯文本展示）。

## 3. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-83.1 | 模型解析/capability | `documentation` Markup/string、额外编辑数组计数、类型错误 fail-closed；非 Dart resolveSupport | **已完成** |
| LH-83.2 | 有界只读 resolve | `resolveProvider` 门、前 maxResolutions、对象结果、无 data/编辑文本输出；工具展示 docs/additional_edits | **已完成** |
| LH-83.3 | fake 回归/门禁/文档 | resolve 成功不泄漏 data/编辑文本、无 provider 不请求、数组响应 fail-closed、文件不变；294 测试/build/docs/commit | **已完成** |

## 4. 成本、风险与回滚

- R1：`code_completion` description 537→722 ASCII 字符（+185，约 46 token 本地
  粗估、非 provider tokenizer），说明 resolveProvider 语义、documentation 与额外
  编辑计数；无新工具/schema/依赖。收益：延迟解析 server（任意语言）的 completion
  预览能展示 API 文档和是否有额外编辑（仅数量，仍不应用）。
- 安全：completionItem/resolve 是只读 LSP 请求；只发送 server 自己返回的 item
  map；hard maxResolutions=max_items，畸形/非对象响应 fail-closed；不输出 data，
  不输出 additionalTextEdits 的文本/范围，不写文件；`code_rename_apply` 等写边界
  不变。
- 回滚：移除 capability/resolve 循环/新增字段和解析即可恢复旧行为；无 resolve
  provider 的 server 输出不变。

## 5. 交付结果

- `language_server_client.dart`：非 Dart `completionItem` 增加 resolveSupport；
  `LspCompletionItem` 增加 `documentation`/`additionalEditCount` 严格 parse；
  `readCompletion(maxResolutions=20)` 解析 raw list 并在
  `completionProvider.resolveProvider==true` 时按序只读调用
  `completionItem/resolve`（最多 maxResolutions；结果非 Map 抛
  `Unexpected completionItem/resolve result (not an object).`）。
- `workspace_read_only_tools.dart`：`code_completion` 传 `maxResolutions:maxItems`；
  输出追加有界 `documentation=`（300 字符单行裁剪）与 `additional_edits=N`；
  更新 description。
- `multi_language_lsp_test.dart` 新增 1 个 fake LSP 测试：`resolve_completions:true`
  时初始 item 带 data，resolve 返回 documentation MarkupContent 与
  additionalTextEdits；输出含 `detail=resolved fake detail`、
  `documentation=**Resolved docs** More details`、`additional_edits=1`，不泄漏
  data 或额外编辑文本，日志恰 1 次 `completionItemResolve`，源文件不变；
  `resolve_completions:false` 不请求 resolve且显示原 detail；`malformed_completion_resolve`
  数组响应明确 error、源文件不变。
- 全量门禁：**294 测试通过**（domain43/contracts2/adapters197/UI29/app23）、
  格式 130、架构 67、`flutter analyze` 无问题、Windows Release 成功；无新依赖。
- 文档：ADR 0008 补记、README/AGENTS/roadmap/architecture/quality §4.109。
- 本地提交（未 push/tag）：`<LH83_FEAT_HASH>` —
  `feat: resolve completion item details read-only`；随后
  `docs: close LH-83 completion resolve batch`。

## 6. 未验证与后续

- 未在真实 server 上触发 resolved completion 文档样本；fake LSP 覆盖协议路径。
  真实 gopls/clangd 既有 completion 测试继续走 direct/无 provider 路径。
- 未实现补全项应用、额外编辑预览/应用、Markdown 富文本渲染或 docs 全文；超过
  max_items 的项不 resolve。受控输入等其他阶段仍按确认门处理。
