# ADR 0014：C6 受控插件宿主（Accepted，分片实现中）

> 日期：2026-12-21。状态：**Accepted（2026-12-22 用户回复“按你的建议走”，
> 接受本 ADR 首版边界；分片实现中，尚未完成真实执行/安装）。** 在实现真实
> 安装/启用/执行前仍须遵守下述分段边界/验收；现有只读 domain manifest 校验与
> `capability_manifest_audit`/`capability_manifest_catalog`（ADR0012）继续有效。

## 用户确认后的最小边界（2026-12-22，LH-277）

- 用户回复“按你的建议做”，确认首版只做**声明型 prompt/tool 模板贡献**：
  不允许插件代码、子进程、FFI/原生 DLL、网络或后台常驻；贡献需求必须逐次审批、
  受预算约束、默认关闭、不自动执行。未要求签名/哈希白名单/来源认证作为本轮门槛
  （声明只标本地未验证）；持久化/备份/隐私沿用现有显式 store 做法，不扩大范围。
- 本轮仅新增已激活声明的只读 prompt 贡献计划
  `InstalledCapabilityPromptPlan`/`planPromptContributionForLease`（store重新
  校验 manifest、gate.isActive lease、id/version/scope/预算匹配；无实际prompt/tool
  注入/模型请求改变）。真实 host/model wiring 仍需后续独立切片、逐次审批与验收。

### 有界能力贡献渲染（LH-278，2026-12-22）

- adapters 新 `renderCapabilityPromptContribution(plan,{maxChars})`：只在
  plan非空且完整输出≤maxChars(默认/上限12000)时返回动态文本，含明确
  session-approved local declaration/untrusted content/not system policy标记、
  id@vN/scope/声明token/fragment id@vN/content；null/空→''，不足→''不分段，
  非法maxChars→ArgumentError；无IO/执行/网络/模型请求/assembler注入，仍需未来
  独立host wiring与逐次审批验收。

### 已批准能力动态上下文读取器（LH-279，2026-12-22）

- adapters 新 `CapabilityPromptContext({service,leases})`：不可变 id→lease map，
  `render()` 每次重新 gate.store 校验，跳过撤销/失效/超限单项，合并总字符
  >12000整体返回''，空/无active→''，tamper抛FormatException；可作
  HarnessPromptAssembler.dynamicContextProvider，但目前无 assembler/app/CLI/
  模型请求 wiring，仍仅声明型动态文本 provider。

### CLI 能力声明终端审批 helper（LH-280，2026-12-22）

- app 新 `activateCliCapabilityPromptContext`：显式 store+1..8唯一id+交互终端，
  经 `promptCliInputApproval` 现有终端 y/yes/批准/同意逐id审批，全部成功返回
  `CapabilityPromptContext`；denial/EOF/缺失id/未允许scope返回null不返回部分
  context；无终端/非法参数FormatException；独立broker用完dispose。仍仅声明型
  prompt片段provider；尚未接 slh_chat flags/dynamicContextProvider/模型请求。

### slh_chat 能力声明 flags 接线（LH-281，2026-12-22）

- `slh_chat` 新 `--capability-store <dir>`+重复 `--capability-id <id>`（必须同用，
  1..8个）；在gateway/网络前调用 `activateCliCapabilityPromptContext`要求交互
  终端逐id审批，拒绝/失败/无终端退64不创建gateway；批准后
  `composeCliDynamicContextProviders` 将workingSet与
  `CapabilityPromptContext.render` 合为dynamicContextProvider交HarnessPromptAssembler
  （stable prefix不变）；默认无flags时旧行为不变。仍声明型prompt片段，无执行/
  工具注入/子进程/FFI/网络。

### 动态上下文进入 prompt 组装回归（LH-282，2026-12-22，仅 test）

- 扩app CLI capability成功test：使用真实 HarnessPromptAssembler.assemble 验证
 批准的 capability+workingSet provider 输出进入 dynamicContext（含
  session-approved local declaration/RAW内容/WS_CONTEXT），stablePrefix exact
  sentinel、systemPrompt以stable前缀+空行开始；仍是组装层验证，非真实交互终端
  模型HTTP请求。

### 已批准能力进入 loopback 请求回归（LH-283，2026-12-22，仅 test）

- 扩app test：helper批准context→compose workingSet→真实HarnessPromptAssembler
  →真实OpenAiResponsesGateway→本机loopback HttpServer；捕获请求instructions
  以STABLE_PREFIX_SENTINEL开头且包含WS_CONTEXT/RAW_PROMPT_SENTINEL/
  session-approved local declaration；SSE解析ModelTextDelta capability-ok。
  仅测试内fake终端y，无外网/无真实交互终端子进程/无工具执行。

### 关闭能力路径零残留（LH-288，2026-12-22，仅 test）

- 扩 loopback 成功测试：同一真实 gateway 再发仅working_set/无capability请求，
  断言instructions无capability贡献标记/RAW sentinel，仍含stable前缀+WS内容；
  证明关闭路径不残留已批准能力文本。仍未完成真实交互终端子进程E2E/桌面走查。

### 撤销后组装层即时移除（LH-289，2026-12-22，仅 test）

- 扩 loopback/assembler 成功测试：批准生效后通过公开 gate.revoke(id) 撤销；
  context.render空、combined仅剩workingSet，再次assemble动态区不含能力标记且
  stablePrefix不变。证明租约撤销对下次组装生效；仍测试层，无真实终端子进程。

### CLI 动态上下文失效 fail-closed（LH-285，2026-12-22）

- `_ChatSession.ask` 在 assemble 周围捕获 FormatException（如验证过的能力动态
  上下文因store记录篡改/变化失败），输出通用 `[上下文错误]` 并 return false，
  在cancel/审批/gateway之前不发送该轮模型请求；不泄露异常/原始内容。既有
  context/combined 篡改传播断言扩展（无新计数）；仍无直接子进程中途篡改用例。

### 能力声明审批专用文案（LH-286，2026-12-22）

- `promptCliInputApproval` 新增可选heading/note/promptLine默认不变；能力helper
  使用 `能力声明启用审批`，明确“声明尚未启用、不会执行插件代码、批准仅创建本次
  会话内存租约，拒绝/EOF不启用”；成功判定仍仅y/yes/批准/同意；无执行/注入。

## 背景与目标

ADR0012 的只读审计能验证声明形状，但不证明插件可信或可运行；roadmap C6 的
可选插件宿主仍需要来源信任、安装/升级/卸载、权限逐次审批、隔离执行、失败
回滚与可审计证据。没有这些，自动加载/执行任意本地代码会越过现有权限模型，
因此不能仅凭“C6 方向已确认”实现。

## 提议的最小可信边界（若用户接受后）

1. **范围**：仅本地显式选择的插件包目录/清单，无市场、无自动下载、无自动
   更新、无网络注册表；插件声明仍用现有严格 manifest（≤64 KiB/深度/节点/
   重复键/未知字段拒绝）。不宣称签名或可信来源，除非之后有独立校验设计。
2. **安装/启用分离**：安装仅复制/校验声明到显式本地目录（不写 workspace/
   git，不覆盖已有插件，冲突拒绝）；启用是有时效的 session/task 级开关，
   默认关闭、关闭即不注入任何 prompt/tool、不读插件额外文件；卸载/回滚需
   保留原文件或有明确备份，不自动删除用户文件。
3. **执行权限**：插件代码/命令/工具必须通过独立工具调用，逐次由
   `SlhInputApprovalRequest`/broker 真实 surface 审批；审批显示插件 id/版本、
   权限与具体动作；模型/工具返回/页面文本不能代替用户确认；不允许后台常驻
   或自动启动。每个权限声明只描述需求，不等于授予权限。
4. **隔离与资源**：离线/无网络默认；子进程/工作区访问权限白名单；budget/
   timeout/cancel/输出上限/进程树清理沿用既有边界；确需 FFI/原生 DLL 或
   任意代码执行时，先证明隔离/卸载/失败清理，不能直接放主进程执行。
   超时或权限拒绝必须 fail-closed，不保留后台。
5. **审计与回滚**：记录插件 id/版本/hash、安装来源路径、启用/禁用/卸载动作
   与结果（不含 secrets/原始 prompt）；失败安装/启用要可回滚到旧状态；
   未签名 manifest 只可标“本地未验证声明”，不显示可信认证。
6. **验收门槛**：必须包含真实安装/卸载失败、越界路径、权限拒绝、取消/超时、
   恶意/畸形 manifest、禁用时零注入/零调用/零后台、并发/重启状态等自动
   测试与 Windows 实测；未满足前只保持只读审计，不发布真实宿主。

## 未决问题（需要用户确认）

- 是否接受“本地显式包、无市场/自动下载、逐次审批、session 级启用”的首版
  范围？是否需要签名/哈希白名单或来源认证作为更早的门槛？
- 插件代码允许的能力边界：仅声明型 prompt/tool 模板，还是允许子进程、
  FFI/原生 DLL、网络？若允许，隔离实现（AppContainer/Job Object/其他）与
  失败清理责任由谁接受？
- 安装/卸载的持久化位置、保留备份与用户确认 UI；插件包许可证/第三方声明
  及用户数据隐私边界。
- 在未接受前，仓库只保留 Proposed 设计与只读审计；不会安装/启用/执行插件，
  不新增依赖或权限。

## 成本与回滚

- 当前只新增本 ADR（0 token/0 依赖/0 执行能力）；实现后 R1/R5 需重新评估
  prompt/schema/存储成本并保留默认关闭。
- 回滚：删除本 ADR/文档记录即回 LH-254；没有生产/存储/权限变更。

## 结论

记录受控 C6 宿主的 Proposed 边界与未决安全选择；ADR0012 仍为 Proposed 的
只读审计约束。等待用户接受/修订本 ADR 前，不实现安装/启用/执行。

## 已实现的首个安全切片（LH-257，2026-12-22）

- 用户接受首版边界后，先在既有 `capabilityManifestRead` 门控下新增
  `capability_manifest_stage` / `capability_manifest_staged`：仅把一份通过
  严格校验的 workspace manifest 暂存在当前 `_Workspace` 会话内存，默认
  enabled=false、injected=false、persist=false，列出 id/version/kind/相对
  路径/sha256；每个会话最多 8 个，重复 id/重复读取拒绝，新工具实例清空。
- 仍不写任何文件（无持久安装）、不注入 prompt/tool、不启用/执行插件、不
  联网/新依赖/新权限；只是真实宿主前的会话内声明暂存。无 gate 时所有新工具
  不出现；ADR 其余安装/启用/隔离/审批边界仍需后续分片实现与验收。

## 第二切片：声明安装存储（LH-258，2026-12-22）

- 新增受信 composition-root 库 `CapabilityManifestInstallStore`：从显式
  workspace manifest 校验后原样复制到显式 store root，使用 sha256(id).json
  文件名、唯一临时文件原子 rename、不覆盖/重复id拒绝/最多32份、canonical
  路径防越界、≤64KiB strict decoder；list 仅元数据，损坏或篡改 fail-closed。
  此库尚未接线 app/UI/CLI/模型工具；条目始终 disabled，无 enable/execute/
  inject/network/新依赖；仍不满足真实启用、审批、隔离或卸载要求。

## 声明存储卸载（LH-259，2026-12-22）

- `CapabilityManifestInstallStore.uninstall(id)` 只删除本 store 的
  `sha256(id).json` 常规声明副本：缺失 false，损坏/篡改/非普通文件/超限/
  id不匹配 fail-closed 不删除，校验后删除并允许从仍存在的 workspace 源重新
  安装；不删源文件/目录/其它文件。仍无 app/UI/CLI/模型工具接线、启用、执行
  或注入，真实隔离/审批/备份升级仍待后续。

## 声明版本升级（LH-260，2026-12-22）

- `CapabilityManifestInstallStore.upgradeFromWorkspace` 仅对已安装同 id 的声明
  副本升级到严格更高 version：新字节先写唯一temp flush，旧target改名备份，
  rename新版本并read-back sha256核对，成功后删除备份，失败恢复旧target/清理
  temp；拒绝未安装/降级且不改旧记录。只处理禁用声明副本，无启用/执行/注入/
  自动更新/签名校验/并发锁/崩溃恢复；尚未接app/UI/CLI/模型工具。

## 声明管理 CLI（LH-261，2026-12-22）

- 新增 `bin/slh_capabilities.dart` → `runCapabilityManifestCli`：显式
  `--store <directory>` 下执行 `list/install/upgrade/uninstall`，管理禁用声明
  副本（复用 install/uninstall/upgrade store 校验）；--help/--version，退出码
  0/64/65/66；仅元数据输出无 raw，无模型/工具/网络/secret读取/执行。无默认
  store 路径，操作者直接运行 CLI；尚未接 app UI/模型工具或真实启用审批/隔离。

## CLI 机器可读列表（LH-262，2026-12-22）

- `slh_capabilities --store <dir> --json list` 输出单行固定 schema
  `slh.capabilities.v1`：`declarations` 仅 id/version/kind/sha256/
  stored_file_name/enabled=false/executed=false，无 raw 内容/绝对路径/密钥；
  `--json` 仅可与 list 同用（其它命令64）；仍是禁用声明管理，无启用/执行/
  注入/联网/新依赖权限。

## CLI 所有命令的 JSON（LH-263，2026-12-22）

- `slh_capabilities --json` 可用于 install/upgrade/uninstall：install/upgrade
  输出 schema slh.capabilities.v1 + operation + declaration（同一公开元数据
  enabled=false/executed=false）；uninstall 输出 operation/id/removed=true。
  错误仍stderr纯文本、退出码不变；仍仅禁用声明管理，无启用/执行/注入/联网。

## 声明列表只读 UI（LH-264，2026-12-22）

- `slh_ui` 新 `CapabilityDeclarationSummary`/loader provider 与
  `SlhCapabilityDeclarationsDialog`/Button；settings dialog 仅在 app 注入 loader
  时显示入口，显式 store 路径→只读元数据列表（enabled=false/executed=false）；
  UI不IO。app loader 用 `CapabilityManifestInstallStore.listInstalled()` 映射
  UI摘要并在 main 两个 ProviderScope 注入。无安装/升级/卸载/启用/执行/注入；
  未做真实桌面截图/TTY走查。

## 审批会话启用租约（LH-266，2026-12-22）

- 新纯 domain `CapabilityActivationGate`/不可伪造 `CapabilityActivationLease`：
  session-scope manifest 经既有 `SlhInputApprovalBroker` 的真实单次 request/
  decision批准后才生成内存租约；无surface/denied/cancel/无session scope/
  disposed fail-closed；同id同version复用现有租约、同id异version需先revoke；
  revoke/revokeAll/dispose使旧租约失效。仅状态门：未接 store/UI/CLI或prompt/tool
  注入/插件执行/权限授予/存储/IO；未实现真实宿主。

## 激活租约 session/task scope（LH-270，2026-12-22）

- `CapabilityActivationLease.scope`/`activate(scope:)` 支持显式 session 或 task
  scope（默认session）；scope 必须在 manifest allowedScopes 且仅限session/task，
  否则不调审批 handler 直接 null；审批动作按实际 scope 显示并声明仅内存租约；
  同id同version同scope复用，异version/scope需先revoke。仍纯domain状态gate，
  无真实执行/注入/持久化/过期时间/宿主 wiring。

## 已安装声明可信读取（LH-272，2026-12-22）

- `CapabilityManifestInstallStore.readInstalledManifest(id)`：空id/缺store→null；
  非目录/非普通文件（含链接）/超64KiB/严格decode失败/记录名与manifest.id不符
  →FormatException；成功后返回重新校验的 `CapabilityManifest?` 供受信host。
  仅声明读取API，不启用/注入/执行/写文件；无真实host wiring。

## 已安装声明→审批激活服务（LH-273，2026-12-22）

- adapters 新 `InstalledCapabilityActivationService({store,gate})` 与
  `activateInstalled(id,{scope,cancel})`：仅用store `readInstalledManifest`
  的重新校验manifest交给 `CapabilityActivationGate`；缺失/未允许scope直接
  null且不调用审批；tamper/格式错误在审批前传播FormatException；获批返回
  in-memory session/task lease。仍无真实执行/注入/持久化/宿主/UI wiring。
