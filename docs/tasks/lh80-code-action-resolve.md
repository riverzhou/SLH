# LH-80 编程助手长程任务卡：code_actions 的只读 codeAction/resolve

> 状态：**已完成（2026-12-21）**。本轮沿用编程助手长程目标授权；仅让既有只读
> code actions 预览更完整，扩展 LSP capability 与有界 resolve 解析，不执行命令/
> 不应用编辑、不改变写权限。

## 1. 目标

按 LSP，server 可返回带 `data` 的延迟解析 code action（无 `edit`/`command`）；
客户端声明 `codeAction.dataSupport`/`resolveSupport` 后，可发只读的
`codeAction/resolve` 获取真正 edit/command。当前 SLH 不声明 resolve 能力且只解析
初始结果，因此对这类 server（任意语言）预览不完整。补齐：

1. 非 Dart 的 `initializeSession` 客户端 `codeAction` 能力增加 `dataSupport:true`
   与 `resolveSupport.properties:['edit','command']`；保留原有 literal/
   isPreferred/disabled 支持。
2. `readCodeActions` 增加 `maxResolutions`（包装器传 `max_items`）：仅当
   `codeActionProvider` 为对象且 `resolveProvider:true`，对缺 edit/command/资源
   操作的 unresolved action 发 `codeAction/resolve`，最多 `max_resolutions` 个；
   非对象/畸形结果 fail-closed。返回结果不保存 arguments/data 到输出。
3. `code_actions` 仍只读预览：显示 resolve 得到的 edits/resource ops/command
   (仅 id)、永不应用/执行；原有无 resolve 或 direct actions 行为兼容。
4. fake LSP 覆盖 resolve 成功/不触发/畸形；全量门禁/文档/commit。

## 2. 明确不做

- 不执行 code action command，不应用任何 WorkspaceEdit（包括 resolve 返回的
  text edits/resource ops）；不新增 apply-code-action 工具。
- 不增加新工具/schema 字段/依赖/命令来源/常驻 server；只扩展既有 description
  说明 resolve 语义。保留 action arguments/data 不输出。
- 不实现 resolve 重试、取消动态请求、流式部分结果、多 server 并行或真实服务器
  专用优化；不改变资源操作在 apply 前拒绝的既有防护。

## 3. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-80.1 | capability + 有界 resolve | `codeActionProvider.resolveProvider` 门、仅 unresolved、≤maxResolutions、单次 total timeout、畸形 fail-closed、不执行命令 | **已完成** |
| LH-80.2 | 工具接入 | `code_actions` 传 `maxResolutions:maxItems`；resolve 后仍走原 dedup/bounds/脱敏输出；直接 actions 兼容 | **已完成** |
| LH-80.3 | fake 回归/门禁/文档 | resolve 成功不泄漏 arguments/data、无 resolveProvider 不请求、畸形对象报错、源文件不变；全量 292 测试/build；docs/commit | **已完成** |

## 4. 成本、风险与回滚

- R1：`code_actions` description 由约 709→843 ASCII 字符（+134，约 33 token 本地
  粗估、非 provider tokenizer），说明有界只读 resolve 的行为/边界；无新增
  prompt/schema/依赖。收益：支持延迟解析 action 的 server（任意语言）能看到
  实际 edit 数量、目标文件、资源操作与 command id。
- 安全：resolve 是只读 LSP 协议请求，不执行返回 command、不应用 edit；仅声明
  capability 后请求，最多 max_items；失败 fail-closed 不展示半解析结果；原有
  资源操作只读展示/apply 拒绝保持。参数/data 不进入工具输出。
- 回滚：移除 capability/resolve 循环/参数与测试即可恢复旧行为；客户端不声明
  resolve 时 server 通常不会返回 unresolved-only action，旧测试兼容。

## 5. 交付结果

- `language_server_client.dart`：非 Dart `codeAction` 能力新增 `dataSupport`、
  `resolveSupport: {properties:[edit,command]}`；`readCodeActions` 增加
  `maxResolutions=20`，保存原始 raw action、解析初始 actions；在
  `codeActionProvider.resolveProvider==true` 时只对 command/edit/resource ops 全空
  的 action 调用 `codeAction/resolve`，最多 maxResolutions（按 LSP 顺序），结果
  必须为对象→`LspCodeAction.fromJson`；否则抛 `LspException`
  `Unexpected codeAction/resolve result (not an object).`；无 provider/已有内容
  不请求。
- `workspace_read_only_tools.dart`：`code_actions` 调用传
  `maxResolutions:maxItems`；description 更新 resolve 说明；dedup key/输出/预算
  不变，仍隐藏 arguments/data 且不应用。
- `multi_language_lsp_test.dart` 新增 1 个 fake LSP 测试：server 声明
  `codeActionProvider:{resolveProvider:true}` 并返回带 data 的 `Resolved fix`；
  `code_actions` 输出含 `- [quickfix] Resolved fix preferred=true edits=1
  files=example.fake command=fake.resolved.apply`、日志恰有 1 次
  `codeActionResolve`，不泄漏 data/argument 值、源文件不变；无 resolveProvider 的
  fake 配置不产生 resolve 请求；`malformed_code_action_resolve` 返回数组时明确
  error 且文件未变。
- 全量门禁：**292 测试通过**（domain43/contracts2/adapters195/UI29/app23）、
  格式 130、架构 67、`flutter analyze` 无问题、Windows Release 成功；无新依赖。
- 文档：ADR 0008 补记、README/AGENTS/roadmap/architecture/quality §4.107。
- 本地提交（未 push/tag）：`<LH80_FEAT_HASH>` —
  `feat: resolve LSP code actions read-only`；随后
  `docs: close LH-80 code action resolve batch`。

## 6. 未验证与后续

- 未在真实 Rust/Python/TS server 上找到/复验返回 unresolved code action 的样本；
  只用 fake LSP 覆盖 resolve 协议。gopls 既有真实 actions 仍走 direct 路径。
- 未对超过预算的 unresolved actions 提供部分标记/重试；未应用任何 code action；
  resource ops/受控输入等仍按路线图等待独立确认。
