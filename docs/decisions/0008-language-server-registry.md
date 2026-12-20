# ADR 0008：可信语言服务器注册表与多语言 LSP

> 状态：**已接受（2026-12-20）**。依据：用户本轮明确要求以完善、完备、强大的
> 编程助手为阶段目标，自主排期持续执行，并明确要覆盖所有编程语言。本 ADR 只
> 决定语言服务器如何被选择和启动；不扩大密钥、网络、发布或键鼠权限。

## 背景

LH-7…LH-21 的真实代码智能全部绑定 Dart：工具输入校验 `.dart`，启动参数写死
`dart language-server`，并依赖 `$/analyzerStatus` 判断 ready。要让同一组工具
服务多语言/未来任意语言，必须回答两个新问题：

1. 如何在不复制工具/协议实现的前提下，按文件选择 server、languageId、参数和
   initialization options？
2. 谁能决定要执行的本地可执行文件与参数？模型可写的工作区文件不能成为命令来源，
   否则读一个仓库文件就可能升级为任意进程执行。

## 决定

1. **纯 Dart LSP 传输层**：把既有 JSON-RPC/Content-Length/stdio 连接抽成共享
   `language_server_client.dart`；每个请求有硬 timeout，`finally` 关 stdin、kill
   并在 2s 内等待退出；stderr 最多保留 2000 字符（错误只显示清洗后 500 字符）。
   不引入第三方 LSP 客户端依赖，不保留常驻 server。
2. **注册表按扩展名选择**：`LanguageServerSpec` 含 id、显示名、命令、参数、
   扩展名→languageId、可执行文件/不可用原因、可选 initialization options、Dart
   analyzer idle 兼容位。内置保守 presets：Dart、Go（`gopls`）、C/C++
   （`clangd`）、Rust（`rust-analyzer`）、Python（`pyright-langserver --stdio`）、
   TypeScript/JavaScript（`typescript-language-server --stdio`）。agent 不能传
   server 名/命令/参数；只传 workspace 文件路径。
3. **配置只来自用户进程环境**：新增 `SLH_LSP_SERVERS` JSON（最大 64KiB），
   `servers` 数组每项必须显式给 id/command/extensions/languageId（单一
   `language_id` 或多扩展的 `language_ids`），可选 display name、args、
   `initialization_options`、`wait_for_analyzer_idle`。严格拒绝未知字段、重复
   自定义扩展、越界/空值/坏类型；任何配置错误 fail-closed。自定义项优先于同扩展的
   内置项。工作区文件、README、AGENTS、tool input 都不能定义 command/args/env。
   内置路径可用 `SLH_DART_PATH`（既有）以及 `SLH_GOPLS_PATH`、
   `SLH_CLANGD_PATH`、`SLH_RUST_ANALYZER_PATH`、`SLH_PYRIGHT_PATH`、
   `SLH_TYPESCRIPT_LANGUAGE_SERVER_PATH` 覆盖。
4. **无 shell 拼接**：`Process.start(executable, args, workingDirectory: workspace)`
   直接执行；args 必须已是列表；不传递自定义环境、不改变凭据。自定义 command 可以
   是绝对路径或 PATH 上可执行文件名；不把 workspace 相对脚本作为自动发现。
   启动的第三方 server 继承当前进程环境，这是用户选择本地开发工具的正常信任链；
   文档提醒不要把 secret 放入 `SLH_LSP_SERVERS`（配置只存非敏感命令/参数）。
5. **能力门**：initialize 结果里的 `documentSymbolProvider`、`hoverProvider`、
   `definitionProvider`、`referencesProvider` 等必须被 server 明确声明，否则工具在
   发请求前返回明确 error；Dart 的 `$/analyzerStatus` 等待只在 Dart 内置 server
   启用，其他 server 不等 Dart 私有通知。
6. **范围**：本 ADR 只放行 `code_symbols`、`code_definition`、`code_references`、
   `code_hover` 的按扩展名路由。其余 LSP 工具在 LH-22 仍是 Dart-only；写操作/
   diagnostics/多语言 completion 等另立任务卡并保持能力检查、read-before-edit、
   事务回滚约束。仅 Windows 实测；其他平台不宣称通过。

## 备选与拒绝

- **从工作区 `.slh/lsp.json` 自动加载命令**：拒绝。模型/外部仓库可写文件会变成
  任意进程执行与参数注入面；UI 级显式授权是未来候选，需要独立威胁模型/存储/审批。
- **按语言硬编码 if/else**：拒绝。每加一门语言都改工具逻辑，无法实现“任意语言”；
  注册表+配置由用户选择标准 LSP server，新语言不改核心代码。
- **引入第三方 LSP client/下载 server**：本批拒绝。无新依赖、无自动下载；缺
  server 时给安装提示。未来若需自动安装必须另立 ADR/确认。
- **把 server 常驻共享**：拒绝（本批）。每次调用新起并按 timeout 清理，避免生命周期、
  缓存陈旧、跨调用数据残留和后台常驻；以后若证明必要，先有取消/清理/隔离证据。

## 后果

- 正面：模型可对真实 `.go`/`.c`/`.cpp`/自定义扩展做只读代码导航；工具名、schema
  输入与安全边界不变；关闭/未配置的扩展明确 error，不偷偷调用别的东西。
- 成本：四个工具 description 变长以便模型知道多语言可用（R1 记录见 quality
  §4.49）；仅 edit 工具面，无新常驻 prompt/tool；默认/无配置时 Python/TS/Rust
  只是存在 preset，缺 server 报错而非静默。
- 限制：Dart/Go/C/C++ 本机实测；Rust/Python/TS presets 及自定义 server 只验证到
  配置/协议层（自定义用真实 fake LSP 子进程），未实测真实 server；未解决每个
  server 的索引/初始化差异；只传 `initialization_options`，不实现各 server 的
  `workspace/didChangeConfiguration`/settings；非 Dart 写入与其余 LSP 工具未开启。

## 重审

当要增加 LSP 写操作、持久化 server、工作区级配置/UI、自动安装/下载、新平台或
真实 Rust/Python/TS 回归时重审。

## 补记（LH-23，2026-12-20）

在同一可信注册表、capability 门、timeout/清理和无新依赖约束下，只读
`code_completion` 与 `code_workspace_symbols` 已加入多语言路由：

- `code_completion` 按 path 扩展名选 server；Dart 保留 analyzerStatus/
  documentSymbol barrier，其他 server 使用其真实完成结果。
- `code_workspace_symbols` 可选 `path` 指定语言 server 并作为 seed 打开文件；
  非 Dart 在 workspace/symbol 前发有界 documentSymbol barrier（仅当 server 声明），
  省略 path 仍默认 Dart。它是只读观测，不授予编辑权限。
- `code_actions` / `code_format` / `code_rename_preview` / `code_rename_apply` /
  `code_diagnostics` 仍 Dart-only；LSP 写操作/通知等待另立任务卡与测试。

## 补记（LH-24，2026-12-20）

共享 LSP 连接增加有界等待目标 URI 的首个
`textDocument/publishDiagnostics`（空列表也视为完成；沿用总 deadline、timeout、
kill/清理，不固定 sleep），并解析为 `LspDiagnostic`。在同一可信注册表/能力门
约束下：

- `code_diagnostics` 对 Dart 文件/目录或无 paths 仍保持原 Dart analyzer 语义；
  非 Dart 只接受显式 1–20 个 workspace 文件且须选择同一可信 LSP server；目录、
  多语言混合 server 明确拒绝；输出/过滤/截断/总 timeout 与只读边界不变。
- `code_actions` 按扩展名多语言化；Dart 仍等 analyzerStatus idle，非 Dart 先等首个
  publishDiagnostics 构造 context，再发真实 `textDocument/codeAction`；仍只预览，
  不应用 edit/command。
- `code_format` / `code_rename_preview` / `code_rename_apply` 仍 Dart-only；
  写操作/更多 notification 同步、pull diagnostics、后台索引另立任务卡。

## 补记（LH-25，2026-12-20）

在同一可信注册表、能力门与显式 edit 权限下，`code_format` /
`code_rename_preview` / `code_rename_apply` 加入多语言路由：

- `code_format` 按扩展名选 server 并调用真实 `textDocument/formatting`；
  `dry_run` 不写文件/不改 hash；apply 保留 read-before-edit/hash、写入前复核、
  `_atomicWrite`、read-back、失败恢复、`_originals`/restore_file。
- rename preview/apply 用真实 `textDocument/rename`（changes/documentChanges
  text edits）；preview 只读；apply 要求所有受影响文件 fresh read/hash、UTF-16
  range 校验/逆序应用、原子写/回滚，不应用 resource ops/任意外部路径。
- `.dart` 保留严格 Dart 标识符 new_name 校验；其他语言用非空/≤200/无空白或
  控制字符的保守校验，语义由 server 决定。Dart 行为/输出兼容。
- 仍不支持 rename file/copy/delete 等 resource operations、全仓格式化、常驻 server
  或 didChangeConfiguration；不增加依赖/新命令来源。

## 补记（LH-26，2026-12-20）

真实 pyright/typescript-language-server/rust-analyzer 验证暴露的兼容修复不改信任
模型或增加命令来源：

- 非内置 Dart server 的 initialize 客户端能力补齐 `publishDiagnostics`、
  completion、codeAction literal/preferred/disabled、rename、formatting；Dart
  内置能力不变。更多真实 server 因而按标准启用诊断/结构化 action。
- `publishDiagnostics` 通知与请求目标 URI 通过内部规范化文件 key 匹配（Windows
  小写盘符/解码 `%3A` 等差异）；非 file URI 保留原串，输出/写路径不因该 key 改小写。
- 仅内置 Rust preset 的 `waitForServerStatus` 声明
  `experimental.serverStatusNotification` 并等待 `experimental/serverStatus`
  quiescent=true 后发语义请求；custom server 配置暂未暴露该开关，仍由 server
  自身/现有 timeout 语义约束。
- Windows LSP 清理可在 finally 用 `taskkill /PID <pid> /T /F`（参数数组、timeout）
  收尾包装器子进程，再直接 kill/等待；仍保留硬 timeout 与不常驻。无新依赖/
  自动下载；验证用 server 仅安装于本机忽略目录/工具链组件，不属于应用分发。
- TypeScript 验证需要兼容的 TypeScript 5（server 6.1.0 + TS 5.9.3 成功；TS 7.1.2
  缺 `tsserver.js` 被拒绝）；install hint 已提示 `typescript@5`。未实现
  didChangeConfiguration/settings、pull diagnostics、全仓诊断或 resource ops。

## 补记（LH-27，2026-12-20）

可信 server 定义进一步支持标准配置接缝，仍只来自用户进程环境：

- `SLH_LSP_SERVERS` server 条目可带可选 `settings` JSON object 与
  `wait_for_server_status` boolean。错类型 fail-closed，仍受总 64KiB/未知字段/
  重复扩展等约束。
- `settings` 只在 `server.settings != null` 时声明 `workspace.configuration=true`；
  `workspace/configuration` 的每个 item 按 `section` 返回精确 key 或点分嵌套
  map 值，无/空 section 返回完整 settings，缺失 section 返回 null；无 settings
  时延续全 null。settings 仅驻留进程内存，不写盘/日志/prompt/模型输出。
- `wait_for_server_status=true` 让自定义 server 复用内置 Rust 的
  `experimental.serverStatusNotification` + `experimental/serverStatus`
  quiescent 等待；内置 Rust 默认仍 true，其它默认 false。
- 不做 settings 自动推送/didChangeConfiguration/动态注册/UI 编辑或工作区文件
  配置来源；不新增依赖/工具/prompt 资产。

## 补记（LH-28，2026-12-20）

`code_workspace_symbols` 省略 `path` 时的默认可信选择：

- 仅读工作区根目录是否存在固定 manifest 文件，按 `pubspec.yaml`→Dart、
  `go.mod`→Go、`Cargo.toml`→Rust、`pyproject.toml`/`requirements.txt`/
  `setup.py`/`pyrightconfig.json`→Python、`tsconfig.json`→TypeScript、
  `compile_commands.json`/`CMakeLists.txt`→C/C++ 的固定优先级选择；全部缺失
  回退 Dart 保持旧行为。manifest 只选择可信注册表中的 server，不提供 command/
  args/settings/环境；显式 `path` 仍最高优先。
- 非 Dart 自动从有界 `_walk` 的同扩展文件选 seed（相对路径浅→深、再字典序），
  读取文本/哈希；无匹配源文件明确 error。manifest 命中但 server 不可用时
  fail-closed，不回退 Dart。输出新增 `selection: ...` 审计行。
- 本补记不改变 `code_diagnostics` 非 Dart 显式文件边界，不增加新工具/依赖/
  prompt/自动下载。

## 补记（LH-29，2026-12-20）

非 Dart `code_diagnostics` 的目录/工作区有界扫描：

- 显式非 Dart 文件仍优先决定单一 server；多个显式文件若属于不同 server 仍报错；
  Dart 与非 Dart 显式文件混合仍报错。只有目录或 no paths 时使用 LH-28 的固定
  根 manifest 自动 server 选择；无 manifest 的 Dart 默认路径保持。
- 扫描复用 `_walk`（≤5000 文件/30000 扫描、忽略内建目录、不跟随 symlink），
  按所选 server 的扩展名过滤、canonical 路径去重并按相对路径排序。一次调用
  最多 20 个非 Dart 文件，超限/零匹配直接 error，不静默截断；timeout 总预算
  与逐个文件 LSP 连接不变。
- 不实现单调用混合多语言 server 分组（需拆调用）；不新增工具/依赖/prompt 资产；
  只更新 `code_diagnostics` description。工具输出 hash 来自发送给 server 的字节。

## 补记（LH-30，2026-12-20）

多文件非 Dart 诊断复用单 server 会话：

- client 把生命周期抽为 `_withLanguageServerConnection`（启动/错误映射/finally
  清理），拆分 `initializeSession` 与 `openDocument`，保留
  `initializeDocument`/`readDiagnostics` 单文件语义。`readDiagnosticsBatch` 在
  一个 process/connection 内 initialize 一次，逐文件 didOpen 并等该 URI 首个
  publishDiagnostics；Rust waitForServerStatus 只对首个 didOpen 后 quiescent
  一次，Dart waitForAnalyzerIdle 逐文件；结果顺序与输入一致。
- `_codeDiagnosticsLsp` 对所有文件先读 UTF-8/hash 并扣减总 timeout，再单次 batch；
  仍受 min_severity/max_items/≤20文件/≤20000 输出限制；错误/超时 finally 用
  原 taskkill 树/直接 kill 清理。footer 标出 one server session。
- 不实现跨调用常驻连接/缓存、并行多连接或单调用多 server 分组；不新增依赖/
  工具/prompt 资产/description 变更（R1 +0）；仍不做 didChange/pull diagnostics。

## 补记（LH-31，2026-12-20）

`code_diagnostics` 的 opt-in 多 server 分组（`all_languages:true`）：

- 默认 false 旧行为不变；true 时显式非 Dart 文件可跨多个可信 server，显式目录/
  no paths 用 `_walk` 按已配置/可用 server 的扩展分组（未知扩展忽略、内建 Dart
  排除；显式 .dart 在 all_languages 下 error）。匹配到 server 但不可用 fail-closed；
  跨组总文件仍 ≤20，零匹配/超限 error。Dart analyzer 不混入组。
- 每组仍调用 LH-30 单会话 batch（initialize 一次/逐文件 didOpen）；组按 displayName/
  id 排序；总 timeout 逐组扣减；max_items 按剩余组公平分配（onCounts 回调准确
  统计 even if text clipped）；20k 输出动态按剩余组分配，预算不足 Truncated 列出
  未扫描组；最终 Summary 显示总 shown/组数。组内错误原样 fail-closed。
- 不改信任边界/工作区命令读取；不新增依赖/工具/常驻 prompt 资产；仅
  `code_diagnostics` description + optional boolean schema。仍不做并行多 server/
  跨调用缓存/自动安装。

## 补记（LH-76，2026-12-21）

在同一只读 LSP 边界内新增两个观测工具，不扩大命令/文件/网络权限：

- `code_document_links` 调真实 `textDocument/documentLink`，返回有界 1-based
  range、target URI 字符串（可为空）、可选 tooltip 与查询时源码 SHA-256；
  target 仅作为不可信数据展示，不打开/解析/抓取/发起网络请求。
- `code_lenses` 调真实 `textDocument/codeLens`；仅当 server 明确声明
  `codeLensProvider.resolveProvider=true` 时，对缺失 command 的前 `max_items`
  项发 `codeLens/resolve` 补标题/命令 id。command 永不执行，arguments 与 data
  不回显；输出按 range/title/command 有界排序。
- 非 Dart server 的 initialize 客户端能力增加 `codeLens.resolveSupport` 与
  `documentLink.tooltipSupport`；新增 parser 对 range/类型/缺失字段 fail-closed，
  capability 缺失沿用原有明确 error；每调用仍新起 server + timeout + finally
  清理，不写文件/不改 observed hash。无新依赖/命令来源/常驻服务/prompt 资产。
- 验证范围：gopls v0.23.0 真实返回 3 链接/2 透镜，Dart 内置 server 查询不报错
  （可为空集）；自定义 server 用 scripted fake 覆盖 resolve/预算/能力缺失/
  畸形结果。未在真实 Rust/Python/TS server 复验这两个工具，也不声称执行了任何
  lens command。未来 documentLink resolve/自动执行 lens/resource ops 仍需另卡。

## 补记（LH-77，2026-12-21）

修复 `WorkspaceEdit` 解析对 resource operations 的静默忽略，收紧写前语义：

- 新增 `LspWorkspaceEdit`（text edits + resource operations）和
  `LspResourceOperation`；解析 `documentChanges` 的 create/rename/delete，
  校验必需 URI（`uri` 或 `oldUri`/`newUri`）、options 布尔值与已知 kind；畸形/
  未知 kind/缺少 uri 明确 `LspException`，不再静默丢弃。
- `code_rename_preview` 与 `code_actions` 只读报告资源操作（有界、URI 单行裁剪），
  明确 NOT applied；从不访问目标 URI。`code_rename_apply` 在任何写入前遇到任意
  resource operation 即整体 error（含数量/kind），不产生部分文本重命名、不改
  observed hash、不进入 restore_file 路径。普通 text edits 的 read-before-edit/
  hash/原子写/回滚保持原样。
- 未新增文件操作能力：resource create/rename/delete 应用、`willRenameFiles`/
  `didRenameFiles`、跨文件事务仍不做；无新依赖/命令来源/权限或 prompt 资产。
- 验证用 scripted fake LSP 覆盖 preview、apply 拒绝且零写入、code action 资源操作
  和畸形 create；真实 gopls/Dart 既有 rename/actions 测试保持通过，未观察到它们
  返回 resource ops。未来若要实际应用结构性操作，需独立 ADR/任务卡和真实 server
  证据。

## 补记（LH-79，2026-12-21）

扩展可信 server 定义的可选 `manifest_files`，让任意语言自动选择接入既有只读
代码智能，不改变命令来源或权限：

- `SLH_LSP_SERVERS` server 条目可带可选 `manifest_files`（1–16 项，工作区相对
  文件路径，≤240 字符、无控制字符、拒绝绝对/盘符/空段/`.`/`..`，`\` 归一）；
  自定义 server 间大小写不敏感去重，畸形/重复 fail-closed。配置总大小/其他字段
  限制不变；marker 只做存在性检查，不读取内容。
- `_detectManifestServer` 在固定内置 marker 之前按可信 registry 顺序检查自定义
  `manifest_files`；存在 marker 时选择该 server（不可用则该自动选择明确失败），
  否则保持原有 pubspec/go.mod/Cargo/Python/TS/C/C++ 固定优先级。自定义 marker
  优先与自定义扩展名覆盖一致。
- 复用既有选择器的 `code_workspace_symbols`（省略 path）与 `code_diagnostics`
  （目录/no paths 自动扫描）因此支持任意语言自动路由与 seed/扫描；显式 path/
  文件仍按既有扩展名规则。不新增工具/prompt/schema/依赖/写能力；工具 description
  未变（R1 +0）。
- 验证：scripted fake LSP + `Gemfile` 证明自动 workspace symbol（selection
  auto: Gemfile、seed lib/example.fake）与自动诊断（FAKE_WARN/ERROR）；5 组非法
  manifest_files 配置断言。未在真实 Ruby/Java/Elixir server 上验证此路径。

## 补记（LH-80，2026-12-21）

完善只读 `code_actions` 对延迟解析 CodeAction 的支持，不增加执行能力：

- 非 Dart 的 initialize 客户端 `codeAction` 能力增加 `dataSupport:true` 与
  `resolveSupport.properties:['edit','command']`，保留既有 literal/preferred/
  disabled 声明。
- `readCodeActions(maxResolutions)` 在 `codeActionProvider` 为对象且
  `resolveProvider:true` 时，对缺少 edit/command/resource operations 的 action
  按返回顺序发只读 `codeAction/resolve`（最多 `max_resolutions` 个，由工具
  `max_items` 传入）；仅当结果是非空对象时重新解析，否则
  `Unexpected codeAction/resolve result (not an object).` fail-closed。已有
  command/edit 的 action 不请求；无 resolveProvider 不请求。
- resolve 得到的 text edits、资源操作、command id 仍仅作预览展示；arguments/data
  不进入输出，不执行 command、不应用 edit；原资源操作 apply 前拒绝与只读输出
  预算保持。无新依赖/prompt/命令来源；仅 `code_actions` description 说明此语义。
- 验证：scripted fake LSP 覆盖 resolve 成功（edit count/files/command 可见、
  arguments/data 不泄漏、日志一次 resolve）、无 resolveProvider 不请求、数组
  响应 fail-closed。未在真实 server 上找到返回 unresolved action 的样本；
  gopls 既有真实 actions 走 direct 路径保持。

## 补记（LH-81，2026-12-21）

补齐 `code_document_links` 的延迟链接解析，仍严格只读：

- `readDocumentLinks(maxResolutions=50)` 保存原始 link map；仅当
  `documentLinkProvider` 为对象且 `resolveProvider:true` 时，对 `target==null`
  的 link 按返回顺序调用 `documentLink/resolve`，最多 `maxResolutions`
  （工具传入 `max_items`）；结果必须是 Map 并重新通过 `LspDocumentLink.fromJson`
  校验，否则 `Unexpected documentLink/resolve result (not an object).`
  fail-closed。已有 target 或无 provider 不请求；<=0 限额跳过。
- resolve 只补 target/tooltip 元数据并仍作为不可信文本有界展示；不打开/抓取/
  读取 target，不输出 data，不改变 capability 缺失的明确 error。工具 header 改
  为 `targets are reported only; they are never opened or fetched.`，description
  说明 resolveProvider 语义；无新工具/schema/依赖/权限。
- 验证：脚本化 fake LSP 覆盖初始无 target + data 的 link 经 resolve 得到
  target/tooltip、日志恰一次 resolve、data 不泄漏、文件不变；无
  resolveProvider 维持 `(none)` 且不请求；数组型 resolve 响应明确 fail-closed。
  未在真实 server 找到返回 unresolved link 的样本。

## 补记（LH-83，2026-12-21）

只读补齐补全项的延迟文档与额外编辑计数，不应用任何补全/编辑：

- 非 Dart 的 `completionItem` 客户端能力增加
  `resolveSupport.properties:['documentation','detail','additionalTextEdits']`；
  保留 snippetSupport=false/documentationFormat。
- `LspCompletionItem` 严格解析 `documentation`（string 或 MarkupContent.value，
  其余非空类型 fail-closed）与 `additionalTextEdits`（null 或 List；非 List
  fail-closed），只暴露 documentation 文本与编辑数量，不保存额外编辑内容/data。
- `readCompletion(maxResolutions=20)` 仅在 `completionProvider` 为对象且
  `resolveProvider:true` 时对前 `maxResolutions` 个项发只读
  `completionItem/resolve`（工具传 `max_items`）；响应不是 Map 时
  `completionItem/resolve result (not an object).` fail-closed；无 provider 不请求。
  `code_completion` 输出追加有界 `documentation=` 与 `additional_edits=N`，仍只预览、
  不写文件/不改 hash、不执行命令；无新工具/schema/依赖。
- 验证：fake LSP 覆盖 resolve 文档/额外编辑计数、data/额外编辑文本不泄漏、无
  provider 不请求、数组响应 fail-closed、源文件不变；真实 gopls/clangd 既有
  completion 测试保持 direct 路径。未在真实 server 上触发 resolved 文档样本。
