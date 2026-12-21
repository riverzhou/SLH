# ADR 0010（已接受，分步实现）：C4 受控输入的范围、审批与首个切片

> 状态：**已接受并交付首切片（2026-12-21 用户确认 C，AB 都做、全部授权）**：
> LH-95 交付逐调用审批 seam + 浏览器切片 A；LH-96 交付 Windows UIA 切片 B。
> 历史提议正文保留为边界依据；更广动作/应用授权/完整 CUA 仍需另立小步。
>
> 依据：路线图把 C4 受控输入列为独立确认门，要求先说明应用/窗口授权、逐调用
> 审批、输入间隔、敏感动作确认、取消/清理与首平台选择。用户已总体批准长程目标，
> 但没有对以下具体范围作选择；因此本文件只把决策点整理成可选方案。

## 1. 当前事实（代码核对）

- 已完成 C4 的**只读**观察：`browser_snapshot`/`browser_diagnostics`/
  `browser_accessibility_tree`/`browser_screenshot`（隔离临时 headless
  Chrome/Edge）与 Windows `desktop_list_windows`/`desktop_accessibility_tree`；
  这些工具不点击、不输入、不激活窗口、不连接用户日常浏览器 profile。
- `SlhToolSpec` 只有 `readOnly` 等通用字段；`SlhAgentTool.call(input)` 立即执行并
  返回结果，没有逐调用确认参数/回调。`HarnessModelGateway` 通过
  `_SlhHarnessToolAdapter.call` 直接调用工具；`ModelEvent` 的闭合事件集合没有
  “待审批/已批准/已拒绝”事件。UI/CLI 也没有审批对话框/确认提示。
- 现有 `SLH_CODE_MODE=edit`、`SLH_OBSERVE=1` 是**会话/能力级**显式开关，不是逐调用
  审批；`bash` 是用户显式开启的通用前台执行工具（可运行脚本，但不属于 CUA 输入
  反馈无障碍控制）。不得把它们当作逐调用审批已经存在。
- 没有窗口/应用级 allowlist、输入间隔、审批拒绝的结构化结果、敏感动作二次确认
  或输入相关取消/清理实现。

## 2. 需要用户选择的问题

### Q1. 首个授权切片（单选）

- **A（推荐）浏览器隔离输入**：只对 SLH 自己启动的**临时 headless**
  Chrome/Edge 页面经 CDP 做受控输入；绝不操作系统鼠标/键盘、绝不连接用户日常
  浏览器或用户桌面。先用一个无状态有界工具 `browser_interact`，每次显式给出
  初始 http(s) URL 和一小段按序动作（如 `click(selector)`、`fill(selector,text)`、
  `press(key)`），在同一次隔离页面生命周期内执行，然后返回最终 URL/标题 +
  有界 accessibility outline / 可选截图。无跨调用会话/常驻进程。
- **B Windows 桌面受控输入**：只经 UI Automation 对显式 hwnd/元素执行 Invoke/Value
  等语义动作；不做全局原始键鼠坐标注入。需要额外窗口 allowlist、桌面激活/焦点
  与权限设计；风险明显高于 A。
- **C 两者一起**：不建议作为第一切片；范围/审批/测试面过大。
- **D 暂缓**：保持只读观察，不实现输入（当前默认状态）。

### Q2. 逐调用审批面（若选 A/B）

推荐在 UI 与 CLI 两条路径都实现真实逐调用确认：

- UI：每次输入调用弹出明确的动作详情（工具、目标 URL/窗口、selector/动作、
  sensitive 提示），必须由用户明确批准；模型/网页/工具输出不能代批。需要新增
  可测试的审批 seam（例如可注入的 approval 回调/领域事件+controller 状态），
  在没有审批接口或用户取消/关闭时一律不执行并返回结构化拒绝。
- CLI：交互模式逐次在终端确认；非交互模式没有审批面，必须 fail-closed 不暴露/
  不执行输入工具。
- `SLH_*` 环境开关只作为总闸（关闭时零 prompt/零 schema/零调用/零后台），不能
  替代逐调用确认。

### Q3. 是否接受首个切片的初始动作集合与限额（若选 A）

建议只做 `browser_interact` 的以下有界动作：`click` 左键点击一个 selector 的
中心；`fill` 聚焦一个 selector 并用 `Input.insertText` 输入短文本；`press` 仅
Enter/Tab/Escape；最多 8 个动作/调用、总 timeout ≤30s（值待实现卡细化）、文本
≤2k 字符/动作、最终输出≤12000 字符/可选截图沿用现有边界。页面上密码/支付/
文件上传/下载/剪贴板与持久化会话不做；不执行页面 JavaScript 作为输入原语；
不保持跨调用浏览器进程。是否需要全页长截图/多步序列可由你调整。

## 3. 推荐方案 A 的安全边界（待确认后才实现）

1. **默认关闭/零外溢**：仅当 `SLH_CODE_MODE=edit`、`SLH_OBSERVE=1`、workspace
   有效且新增显式总闸（例如 `SLH_BROWSER_INTERACT=1`）同时开启时，才注入
   `browser_interact` 及对应提示片段；关闭时不出现工具/提示、不启动浏览器。
   版本化 prompt 资产/描述与测试在实现时单独设计 R1/R2。
2. **隔离浏览器**：只启动临时 headless Chrome/Edge，独立临时 profile；每次调用
   结束/超时/拒绝/取消都结束整棵进程树并清理 profile；不连接用户正常浏览器
   profile，不读取 cookies/本地存储/剪贴板，不做全局 OS 鼠标键盘输入。
3. **审批是执行前提**：每次工具调用先产生绑定到具体 action/URL/selector 的
   不可伪造审批请求；无批准、拒绝、超时、审批后输入变更/页面变化超界都
   fail-closed；保留拒绝的结构化结果。模型不能通过重试/换工具绕过。
4. **敏感动作与数据**：不在密码/支付/一次性验证码/文件上传字段输入；不显示或
   记录输入文本到日志/证据（审批界面可显示脱敏预览）；不下载文件；不持久化
   会话/截图到工作区；沿用外部页面 untrusted、不执行页面内容为指令。涉及敏感
   操作宁可拒绝并请求人工处理。
5. **资源/取消**：动作数、文本长度、输出、时间、进程树清理都有硬上限；用户
   取消/关闭审批立即不执行；实现前需证明拒绝/超时/无审批接口均零动作。
6. **权限边界诚实**：`bash` 等已授权能力保持原样，不宣称本审批是恶意模型/
   恶意本地脚本的系统级沙箱；本提案只对新增 CUA 输入工具执行逐调用审批。

## 4. 若批准后的验收门（不可跳过）

- 本地测试页（真实 headless Chrome/Edge）按钮点击后 DOM 计数/文本/属性变化
  与截图/无障碍树确认；输入表单提交后页面状态可读，原只读工具仍正常；
- 拒绝/取消/超时/缺审批面/开关关闭：输入零执行、零工具暴露/提示、进程退出；
- 多动作/字符/时间/selector 非法/跨域跳转等边界与清理；无用户浏览器 profile/
  剪贴板/本地文件/文件上传/下载；无真实 secret/endpoint 入日志或测试夹具；
- 模型/工具事件、UI 与 CLI 审批交互测试；prompt 版本/成本/回滚说明；
- Windows 真机执行仅证明 Windows；macOS/Linux 另需对应实测，不拿 Windows
  结果代替。

## 5. 备选与拒绝

- **不做逐调用审批，只加全局开启开关**：拒绝（与路线图 C4 明确要求冲突）；
- **直接使用系统级键鼠坐标**：拒绝为第一切片（不可限定 app/窗口且不可恢复）；
- **连接用户日常浏览器或读取其 profile**：拒绝（隐私/副作用/不可隔离）；
- **Web/网络跨域与文件上传下载一步到位**：拒绝（需单独威胁模型/审批范围）；
- **先实现再补 ADR**：拒绝（必须先得到用户对本 ADR/任务卡范围确认）。

## 6. 用户确认（2026-12-21）

用户明确回复：**“选C，AB都做。全部授权。继续自动执行实现目标”**。据此：

1. Q1 选 **C**：隔离 headless 浏览器输入（A）与 Windows UIA 语义输入（B）
   都纳入授权实现范围。
2. Q2 接受：UI 与交互 CLI 都实现真实逐调用审批；非交互/无审批面一律
   fail-closed，不暴露也不执行输入。
3. Q3 沿用提议的首个浏览器切片限额：最多 8 个动作、单动作文本≤2000、
   Enter/Tab/Escape、总 timeout≤30s、输出≤12000；不执行页面 JS 原语、不做
   密码/支付/验证码/上传下载/剪贴板/持久会话。B 的首个切片为显式 hwnd +
   进程 allowlist + 精确匹配唯一 UIA 元素的 Invoke 或 ValuePattern.SetValue，
   不做原始坐标键鼠注入。**LH-96 已按此交付 desktop_interact**；真实 Win32
   BUTTON/EDIT 探针通过，其余 provider/平台/完整 CUA 不在本轮宣称范围。

实现仍需遵守本 ADR 的默认总闸关闭、单次审批、无审批零动作、资源上限、
取消/清理、文本脱敏、UI/CLI 审批交互测试与验收门；具体交付与限制记录在
LH-95/LH-96 任务卡与 quality。ADR 0010 不再是阻塞项。

## 7. 增补：LH-119 opt-in 审批后截图（2026-12-21）

- **范围**：受控浏览器 `browser_interact` 新增可选 bool `screenshot`（默认
  false，沿用原限制与默认关闭 gate）；不新增工具/权限/依赖/存储，不改变
  desktop_interact 或只读 browser_screenshot。
- **逐调用授权透明**：仅 `screenshot:true` 时审批 actions 追加
  `capture one PNG screenshot after all actions (click/press plan only)`；默认
  false 的审批计划不含抓图文字/不抓图。一次批准只授权该精确动作计划+一张图。
- **禁止 fill 计划**：截图可能显示已输入文本，故 `screenshot:true` 与任何
  fill 组合在审批前整体拒绝（零审批/零浏览器）；截图不是输入文本的脱敏通道。
- **输出边界**：批准后同 CDP 会话 `Page.captureScreenshot` PNG；验签/大小
  ≤16MiB/每轴≤16384px；只写系统临时 `slh_browser_screenshots/interact_*`
  （唯一 nonce 文件名），输出 path/bytes/width/height/sha256 并附 MessageImage；
  失败不返回成功图；不写 workspace、不持久化会话/截图、不自动带入后续轮次；
  截图及页面内容视为 untrusted 数据；无 OCR/无页面 JS/无坐标键鼠/无下载上传。
- **R1/验证/回滚**：gate 开才注入 description 831→1056 chars（+225，约56 token
  本地粗估）+ bool schema 约33 token；真实 headless click+screenshot 测试与
  pre-approval 非 bool/fill 拒绝测试见 quality §4.145；移除该可选参数/抓图
  路径恢复 LH-118。ADR 增补不扩大用户已确认 C（AB 都授权）范围之外的能力。
- **后续接缝验证（LH-128/132）**：真实审批 browser screenshot PNG 经 gateway
  注入下一轮 fake model 请求的 ToolResultBlock ImageBlock；另经 host-only
  `ToolOutput.structured`→`ModelToolCallFinished.images`→`ChatToolCall.images`
  在展开工具结果中真实 Image.memory 预览（widget test；不重发模型/不写盘/
  畸形 host metadata 忽略）。仅证明事件/请求/预览接缝，不宣称真实视觉模型
  质量或真实 GUI 手工验收；证据 quality §4.158/§4.163，无新权限/依赖。
- **截图边界补充（LH-135/136）**：四条浏览器截图路径统一校验 PNG signature、完整 IHDR
  chunk(length13/≥33 bytes) 与正尺寸≤16384px；helper 边界测试 + 真实正常 Chrome/Edge
  截图回归，不验证 CRC/完整像素解码/异常 CDP；证据 quality §4.168/§4.169，无新权限/依赖。
- **用户后续确认（2026-12-21，round 76）**：macOS/Linux 验收暂缓、Windows-first，
  其他全部确认推进（更多 UIA actions、Windows 桌面截图、原始键鼠/profile/登录态/
  剪贴板、C5 更深/压缩/回放、C6 插件/发布等）。LH-144 据此新增只读 Windows
  `desktop_screenshot`（显式可见非最小化 hwnd；GDI PrintWindow/BitBlt→有界PNG
  system temp artifact+MessageImage；无输入/激活/workspace写；仅Windows，其它
  平台仅错误；未验证真实第三方/硬件加速/受保护窗口/高DPI）；证据 quality §4.180。
