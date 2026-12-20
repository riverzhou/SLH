# LH-95 编程助手长程任务卡：逐调用审批 seam 与 browser_interact 切片 A

> 状态：**已完成（2026-12-21）**。依据用户对 ADR 0010 的明确确认
> `选C，AB都做。全部授权。继续自动执行实现目标` 实现。本轮交付浏览器隔离
> 输入切片（A）与共享逐调用审批 seam；Windows UIA 切片（B）为 LH-96。

## 1. 范围与设计

### 1.1 共享逐调用审批 seam（domain）

- 新 `packages/slh_domain/lib/src/input/input_approval.dart`：
  - `SlhInputApprovalRequest(toolName,target,actions)`：绑定单次具体计划；
    actions 由工具生成已脱敏摘要，不含 fill/set_value 原文。
  - `SlhInputApprovalDecision.approved()/denied(reason)`：结构化决定。
  - `SlhInputApprovalHandler` 回调；`SlhInputApprovalBroker` 单活动 handler、
    单活动请求。无 handler→`no_approval_surface`；取消→`cancelled`；重叠→
    `approval_in_progress`；handler 异常→`approval_failed`；dispose→
    `broker_disposed`；空拒绝原因归一为 `denied`。一次 request 一次决定，
    不缓存/不重用于后续调用。
- 不把审批当成全局开关：session 级 `SLH_BROWSER_INTERACT=1` 只决定工具可见；
  每次 `browser_interact.call` 必须等待 broker 的新的明确批准。

### 1.2 browser_interact（切片 A）

- 显式总闸：`SLH_CODE_MODE=edit` + `SLH_OBSERVE=1` + `SLH_BROWSER_INTERACT=1`。
  三者缺一时不暴露工具、不出现 v11 prompt、不创建 broker/不启动浏览器；默认
  路径保持 v6/v10。
- 输入：`url`（仅 http/https）、`actions` 1..8：
  - `{type:"click",selector}`：固定定位查询后 CDP 鼠标左键点击元素中心（必要时
    滚动到视口；要求可见/inViewport/坐标有限）；
  - `{type:"fill",selector,text}`：text 非空≤2000 无 NUL；DOM.focus +
    内部固定 Ctrl+A 选择旧文本 + `Input.insertText`；仅允许可编辑且非
    disabled/readOnly 的 input/textarea/contenteditable；password type 与敏感
    命名/placeholder/autocomplete 拒绝；不把 text 回显到审批/工具事件/输出；
  - `{type:"press",key}`：仅 Enter/Tab/Escape；CDP keyDown/keyUp。
  - 未知字段/类型/长度/键/budget/敏感 selector 在审批前拒绝。
- 审批：先构建单次 request（target URL + 脱敏动作摘要 + 隔离 browser 提示），
  `await broker.request`；denied/no_approval_surface 等返回错误且**不启动浏览器**。
- 审批通过后：复用既有 `_launchHeadlessBrowser`（临时 profile/独立进程/
  本机 CDP，无用户日常浏览器/profile/剪贴板/文件）；`Page.navigate` 显式 URL，
  等 load ≤12s；尝试 Page/Browser `setDownloadBehavior=deny`（仅额外硬化，
  非可依赖边界）；每动作后检查当前 origin，跨 origin 导航即停止剩余动作并
  返回错误；总 `timeout_ms` 1000..30000（默认20000）包含启动/navigation，
  超时/拒绝/错误/完成 finally 关闭 CDP/socket + kill 浏览器 + 清临时 profile。
- 结果：`final URL`、`title`、已执行动作数、bounded accessibility outline
  （≤120 nodes、每名≤240 chars、总≤12000）、untrusted/未截图说明；不读取源
  文件、不写 workspace、不做 called JS 以外脚本；不执行页面内容为指令。
- tool spec readOnly=false、maxOutputChars=12000、typed schema/description；
  description 831 ASCII chars（约208 token 本地粗估、非 provider tokenizer）。

### 1.3 UI / CLI 审批面与提示

- UI：`ChatConnection.inputApprovalBroker`；`ChatState.pendingInputApproval`；
  `ChatController.send` 仅在流期间向 broker 安装 handler，把 request 放入状态
  并等待；`respondInputApproval(true/false)` 完成一次决定；取消/异常/流结束
  结算 `cancelled`/`stream_ended` 并清除 panel、清 handler。
  `ConversationPane` 显示 inline 审批 panel（key `input-approval-panel`），
  列工具/目标/动作摘要，批准按钮 `input-approval-approve`、拒绝按钮
  `input-approval-deny`；不可批准自动/重试绕过。
- CLI：`buildCliCodeSession` 仅在 `observe + browserInteract + 交互终端
  (prompt==null && stdin.hasTerminal)` 创建 broker/暴露 browser_interact/
  v11；非交互单条 prompt 不暴露不执行。`_ChatSession.ask` 流期间安装 handler，
  `promptCliInputApproval` 写审批详情到 stderr，只接受 `y/Y/yes/批准/同意`
  （trim 后），其他行/EOF/取消失效为零执行；`_interactive` 改共享
  stdin.readLineSync 以便同一输入流先读用户消息、后读审批行；text 不显示。
- App bootstrap：`chatConnectionFromEnvironment` 在 gate 开启时创建 broker/
  controlled tools，prompt 升 `code_workspace.v11`；`dispose` 释放 broker；
  gate 关闭不创建 broker、不注入 schema/prompt。
- 新版本化 prompt `code_workspace.v11`（v10+v11 追加 841 chars，约211 token
  本地粗估；总 stable 4407 vs 3566）：说明两个受控输入工具、每次审批、拒绝/
  取消零执行、不得绕过/不得敏感操作，必须再观察验证；v10/v6/v9 等保留固定。
- gateway `_toolDetail` 对 browser_interact 的 action.text、desktop_interact 的
  value 生成脱敏摘要（`<redacted: N chars>`）——为 LH-96 的 value 同步做防护；
  其他工具 detail 不变。

## 2. 明确不做

- 不做系统级/模拟全局键鼠、不做用户日常浏览器/profile/cookies/剪贴板/
  文件上传下载/支付/OTP/密码输入、不做持久浏览器会话或跨调用页面复用；
  不将页面/tool 输出当作审批。
- 不实现截图（仍用单独只读 screenshot 工具）；不解析/执行模型提供 JavaScript；
  不把审批当作 bash/恶意脚本的系统沙箱；UI 面板不是系统级模态，不防用户
  自己的本地进程。
- B（Windows UIA）在 LH-96；本轮代码虽已在 gateway redaction 中预留
  desktop_interact 的 value 脱敏，不表示 B 已实现。
- 不改现有 read-only 观察工具语义/权限；不改默认（未设总闸）prompt/工具面；
  不新增依赖/存储/权限/插件。

## 3. 里程碑与验收

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-95.1 | domain broker/seam | 无 surface/取消/重叠/异常/dispose 全拒绝；一次调用一次决定；2 domain tests | **已完成** |
| LH-95.2 | browser_interact 真实执行 | 本机 Chrome/Edge 本地页 click/fill/press 后 title/AX 状态变化；一次多动作只需一次批准；文本脱敏 | **已完成** |
| LH-95.3 | 拒绝/无 surface/敏感/参数/跨域 | 拒绝与无 surface 零 HTTP 请求/零浏览器；8 类非法计划零审批；跨域停止剩余动作；4 个 browser tests | **已完成** |
| LH-95.4 | UI/CLI/app 接入 | UI panel 批准/拒绝/取消 controller tests+widget test；CLI prompt 接受/拒绝/EOF/取消 tests；bootstrap/CLI gate tests；gateway detail 脱敏 test | **已完成** |
| LH-95.5 | 全量门禁/文档/commit | 315 测试（domain45/contracts2/adapters210/UI33/app25）、format141、arch74、analyze/Windows Release；quality §4.121 | **已完成** |

## 4. 成本、风险、回滚

- R1（只在 gate 开启时新增）：browser_interact description 831 chars（约208
  token 本地粗估）；v11 prompt 稳定前缀 +841 chars（约211 token 本地粗估）。
  合计约419 token 本地粗估、非 provider tokenizer。收益：模型知道工具仅逐
  调用批准/拒绝零执行、敏感禁区和必须验证；默认 gate 关闭时这些字符/工具
  schema 均不注入（旧 v6/v10 字节不变）。
- 风险/限制：只隔离临时 headless Chrome/Edge；无 HTTP 拦截，跨域导航动作本身
  可能发生，随后立即停止并报错；不能阻止页面自身脚本网络副作用；不处理
  下载内容（策略尽力 deny）；无截图；无真实 provider 质量 A/B，本轮为控制流/
  安全边界/真实浏览器功能验证，不宣称跨运行稳定性；仅 Windows 本机验证。
- 回滚：删除 controlled_input_tools 工厂/broker/UI panel/CLI line/v11；默认
  gate 未开时本就没有暴露，回滚无数据迁移/存储格式影响。

## 5. 交付结果/验证

- 新 domain file/test；`observation_tools.dart` 新 `createControlledInputTools`
  + `_browserInteract`/解析/校验/CDP 动作/审批/清理；`harness_model_gateway.dart`
  `_toolDetail` 脱敏；`ChatConnection`/`ChatState`/`ChatController`/
  `ConversationPane` 审批面；`cli_code_session.dart`/`cli_input_approval.dart`/
  `bin/slh_chat.dart` 审批面；`chat_bootstrap.dart` 总闸/prompt v11；
  `prompt_profiles.json` 新 v11；ADR 0010 接受记录。
- 测试新增/扩展：
  - domain 2：broker 无 surface/一次一次决定/取消/重叠/异常/dispose；
  - adapters +5（controlled_input 4 + gateway detail 1）：真实 headless 页面
    click/fill/Tab/Save（title/out=Ada Lovelace、4/4 actions、无 workspace 写入）；
    拒绝/无 surface 零 HTTP 请求；非法/敏感/越界计划零批准；跨域停剩余；
    gateway tool detail 掩码；
  - UI +4：controller 批准等待/拒绝/取消；widget panel 批准与拒绝/隐藏；
  - app +2 新 +2 扩展：CLI prompt 接受/拒绝/EOF/取消；bootstrap/CLI gate 与
    v11；原有测试保持。
- 全量：**315 测试**通过（domain45/contracts2/adapters210/UI33/app25）、
  format141、arch74、analyze 无问题、Windows Release 成功；无新依赖。
- 本地提交（未 push/tag）：`<LH95_FEAT_HASH>` —
  `feat: add approved browser interaction and input approval seam`；随后
  `docs: close LH-95 controlled browser input batch`。

## 6. 未验证 / 后续

- 未做真实模型（cloud/Qwen）自动发起审批对话的全链路质量 A/B/test；只在
  真实 headless 浏览器/本地 HTTP + 状态/审批 controller/widget + CLI 调用
  边界测试验证；未做 macOS/Linux 浏览器实测；未验证密码/上传/下载的真实
  页面（敏感路径在审批前/输入前拒绝，未做系统级防护）。B 待 LH-96。
