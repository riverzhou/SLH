# LH-81 编程助手长程任务卡：code_document_links 的只读 documentLink/resolve

> 状态：**已完成（2026-12-21）**。本轮沿用编程助手长程目标授权；补齐延迟解析
> 文档链接的只读预览，不打开/抓取 target，不新增权限或依赖。

## 1. 目标

LSP `DocumentLink` 可只含 range 与 data，真实 target/tooltip 需由
`documentLink/resolve` 获得。当前 `code_document_links` 只解析初始结果，
`documentLinkProvider.resolveProvider` 时缺失 target 显示 `(none)`，对延迟解析
server 不完整。补齐：

1. `readDocumentLinks(maxResolutions)`：server 的 `documentLinkProvider` 为对象
   且 `resolveProvider:true` 时，只对 `target == null` 的链接按序调用只读
   `documentLink/resolve`，最多 `maxResolutions`（包装器传 `max_items`）；结果必须
   为非空对象，否则明确 fail-closed（`Unexpected documentLink/resolve result
   (not an object).`）。已有 target 或无 provider 不请求。
2. resolve 后 target/tooltip 仍只作为不可信展示文本；不打开、不访问、不抓取
   target，不发起网络/文件读取；data 不进入输出；无新工具/schema/权限。
3. 更新 header 措辞为“targets are reported only; they are never opened or
   fetched.”（不再声称未 resolve）；fake LSP 覆盖 resolve 成功/无 provider/畸形。
4. 全量门禁、文档、本地提交。

## 2. 明确不做

- 不访问/下载/读取链接 target；不实现 target 内容预览；不输出 data。
- 不增加新工具、schema 属性、依赖、常驻 server、UI 配置或写操作；不改变
  `documentLinkProvider` 缺失时的 capability fail-closed。
- 不实现超出 `max_items` 的 resolve、重试或并行请求；无 provider 语义不变；
  `code_rename_apply` 资源操作写前拒绝等既有安全边界不变。

## 3. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-81.1 | 客户端 resolve | `resolveProvider` 门、仅 target 缺失、最多 maxResolutions、对象响应、fail-closed；不访问目标 | **已完成** |
| LH-81.2 | 工具接入/措辞 | `code_document_links` 传 maxItems；resolve 后 target/tooltip/data 脱敏；header 表述真实 | **已完成** |
| LH-81.3 | fake 回归/门禁/文档 | 成功 target 补齐且 data 不泄漏、无 provider 不请求、畸形数组 fail-closed、文件不变；293 测试/build/docs/commit | **已完成** |

## 4. 成本、风险与回滚

- R1：`code_document_links` description 516→619 ASCII 字符（+103，约 25 token
  本地粗估、非 provider tokenizer），说明仅在有 resolveProvider 时只读补目标；
  无新工具/schema/依赖/prompt。
- 安全：documentLink/resolve 是只读 LSP 协议请求；仅发送 server 自己的初始 link
  map（含 data）以补元数据，data 不进入输出；不打开/抓取/读取 target；最多
  max_items；非对象结果 fail-closed，不展示部分 resolve 结果。
- 回滚：移除可选参数/能力循环/描述与测试即可回到 LH-76 行为；无 provider 的
  server 当前行为不变。

## 5. 交付结果

- `language_server_client.dart`：`readDocumentLinks(maxResolutions=50)` 收集
  raw link maps 与 `LspDocumentLink`；当 `documentLinkProvider` 为 Map 且
  `resolveProvider==true` 时，对 target 为 null 的 link 按顺序调只读
  `documentLink/resolve`（最多 maxResolutions，<=0 则跳过）；返回值必须为 Map，
  重新经 `LspDocumentLink.fromJson` 校验，否则抛
  `Unexpected documentLink/resolve result (not an object).`。初始/已有 target
  links 保持原行为。
- `workspace_read_only_tools.dart`：调用传 `maxResolutions:maxItems`，header
  改为 `targets are reported only; they are never opened or fetched.`，description
  说明 resolveProvider 行为；result 仍单行裁剪/不得输出 data，target 不加载。
- `multi_language_lsp_test.dart` 新增 1 个 fake LSP 测试：初始无 target 的 link
  带 data，resolve 后显示
  `range=3:1-3:4 target=https://example.invalid/resolved-link
  tooltip=Resolved fake link`，不泄漏 data、日志恰 1 次 `documentLinkResolve`、
  源文件不变；`resolve_document_links:false` 时仍 `target=(none)` 且不发起
  resolve；`malformed_document_link_resolve` 返回数组时明确 error、源文件不变。
- 全量门禁：**293 测试通过**（domain43/contracts2/adapters196/UI29/app23）、
  格式 130、架构 67、`flutter analyze` 无问题、Windows Release 成功；无新依赖。
- 文档：ADR 0008 补记、README/AGENTS/roadmap/architecture/quality §4.108。
- 本地提交（未 push/tag）：`<LH81_FEAT_HASH>` —
  `feat: resolve LSP document links read-only`；随后
  `docs: close LH-81 document link resolve batch`。

## 6. 未验证与后续

- 未在真实 server 上找到返回 unresolved document link 的样本；scripted fake
  LSP 覆盖 resolve 的三条路径。未访问/验证任何 target URL；不保证 target 有效。
- 未标记超过预算的剩余 unresolved 链接；未做重试/并行 fetch；链接 resolve
  仍不获取外部内容。受控输入等路线图门等待独立确认。
