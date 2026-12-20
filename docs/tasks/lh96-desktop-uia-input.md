# LH-96 编程助手长程任务卡：Windows UIA desktop_interact 切片 B

> 状态：**已完成（2026-12-21）**。依据用户对 ADR 0010 的确认 **C（A、B 都做，
> 全部授权）**，在 LH-95 的逐调用审批 seam 上交付 Windows UI Automation 语义
> 输入切片；与浏览器切片共享 `SlhInputApprovalBroker`、UI panel、CLI 终端确认、
> v11 prompt 与 gateway value 脱敏。

## 1. 范围与安全边界

### 1.1 显式总闸与允许窗口

- 只在 `SLH_CODE_MODE=edit` + `SLH_OBSERVE=1` + `SLH_DESKTOP_INTERACT=1` +
  有效 `SLH_DESKTOP_ALLOWLIST`（逗号分隔可执行进程名）时暴露 `desktop_interact`；
  缺任一条件不创建 broker/不注入 schema/不添加 v11 指引。
- `parseDesktopInputAllowlist(String?)`：大小写不敏感、trim、去重；每项
  `^[A-Za-z0-9][A-Za-z0-9._-]{0,119}$`、最多 64 项；空串/空项/路径/空格/非法字符/
  超长/超数使整个 allowlist 为空（fail closed，不静默忽略坏项）。
- 每次调用显式 `hwnd` 必须是当前可见 top-level 窗口；根据
  `listWin32Windows` 的 processName 小写匹配 allowlist，不在表中即错误（零审批/
  零动作）。审批后重新验证窗口仍可见、processName 与 title 未变；窗口关闭/
  复用 hwnd/改标题中止。

### 1.2 精确选择与唯一匹配

- 输入：`hwnd`、`action`（`invoke`/`set_value`）、至少一个精确 selector
  `automation_id`/`name`/`class_name`/`control_type`（每项非空单行≤200、无 NUL/
  CR/LF）；所有给出的 selector 必须同时匹配（AND，control_type 大小写不敏感）。
- 通过 Control View 遍历 UIA 树（最大 depth 10、nodes 500）最多收集 2 个匹配；
  必须**恰好一个且未触及遍历预算**；0/≥2/truncated 都在审批前失败，不执行动作。
- 匹配目标必须 enabled 且非 offscreen；`set_value` 另要求非 password
  (`CurrentIsPassword`)，不写入密码字段。

### 1.3 唯一语义动作

- `invoke`：调用 `IUIAutomationInvokePattern.Invoke()`（via
  `IUIAutomationElement.GetCurrentPattern(UIA_InvokePatternId=10000,
  IID fb377fbe-8ea6-46d5-9c73-6499642d3059)`）；不提供 raw keyboard/mouse/
  坐标/焦点/激活 API 或脚本。
- `set_value`：调用 `IUIAutomationValuePattern.SetValue(BSTR)`（pattern id 10002,
  IID a94cd8b1-0844-4cd6-9d2d-640537ab39e9）；先检查 CurrentIsReadOnly=0；
  value 为字符串（可空表示清空）≤2000 无 NUL，使用 `SysAllocString` 分配 BSTR
  并在 finally `SysFreeString`；不读回/不显示 value。
- 不支持的模式返回明确错误；无重试；动作后要求调用者用只读
  `desktop_accessibility_tree`/其他观察确认真实状态再声称成功。
- FFI 仍只在 ADR 0007 的 `packages/slh_adapters/lib/src/platform/win32_desktop.dart`
  使用 dart:ffi/ffi；没有新依赖。UIA 调用在临时 isolate 中执行，20s 超时后杀
  isolate；COM 对象在 finally 释放/CoUninitialize。

### 1.4 审批/脱敏/UI/CLI 复用

- 调用前 broker 等待新的逐次批准；request target 为
  `hwnd · processName · title`，actions 为 action、selector 值、匹配 target 的
  type/name/id/class、set_value 的 `value=<redacted: N chars>`、语义边界说明。
  拒绝/取消/无审批面零动作；不显示/不记录 value 原文；gateway tool detail
  的 value 也脱敏（LH-95 已接入）。UI inline panel / CLI `y/yes/批准/同意`
  确认复用于本工具，无新审批面。
- v11 prompt 已包含 desktop_interact 的受控指引（LH-95 添加），本轮不改 prompt
  字节；新增 `desktop_interact` description 951 ASCII chars（约238 token 本地粗估、
  非 provider tokenizer），只在 desktop gate 开启且 allowlist 有效时注入。
  readOnly=false、maxOutputChars 12000、typed schema strict additionalProperties。

## 2. 明确不做

- 不做系统坐标键鼠注入、SendInput/SendMessage 作为动作实现、全局热键、桌面
  截图/鼠标轨迹、桌面激活/焦点 API、UIA 整套 pattern（仅 Invoke/ValuePattern）、
  自动重试/跨调用会话、密码/支付/OTP/上传下载/剪贴板；不连接用户浏览器或读取
  用户文件。窗口 allowlist 不是恶意本地脚本的系统沙箱。
- 不实现 macOS/Linux 桌面自动化；不宣称覆盖任意 UIA provider/自定义控件；
  对不支持模式的控件可查看到但动作 fail-closed。
- 不改变浏览器切片 A/审批 seam 语义、旧工具/默认 prompt/工具面；不新增依赖/
  存储/权限/插件。测试 fixture 仅用于临时探针窗口，不进入产品。

## 3. 里程碑与验收

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-96.1 | allowlist + 输入校验 | 合法名字大小写/去重/trim；空项/路径/空格/超长/超数整体拒绝；坏输入审批前拒绝 | **已完成** |
| LH-96.2 | 平台 UIA lookup/action | 精确 AND 唯一匹配、truncated/disabled/offscreen/password/readOnly/unsupported fail-closed；Invoke/ValuePattern COM slot/IID 正确；COM 释放/isolate timeout | **已完成** |
| LH-96.3 | 真实 Windows 探针验证 | 临时 Win32 窗口，真实 UIA invoke 后 status STATIC 变 `Invoked 1`；set_value 后 EDIT EN_CHANGE→`Edit=UIA hello`；批准 request/结果脱敏 | **已完成** |
| LH-96.4 | 拒绝/allowlist/歧义/缺省 | 拒绝零动作/零状态变化；错误 allowlist 不请求审批；两个按钮匹配报 found 2；无匹配报 found 0；非法参数零审批 | **已完成** |
| LH-96.5 | app/CLI 接入/门禁/文档 | app/CLI desktop gate/allowlist 与 v11；全量 319 测试（adapters214）、format143、arch74、analyze/Release；quality §4.122 | **已完成** |

## 4. 成本、风险、回滚

- R1：只在 desktop gate 有效时新增 `desktop_interact` description 951 chars
  （约238 token 本地粗估、非 provider tokenizer）；v11 prompt 已在 LH-95 计入，
  本轮 +0；无新依赖/工具之外的 schema 资产。
- 风险/限制：真实 Windows UIA 执行对标准 Win32 BUTTON/EDIT 验证通过；自定义/
  provider 控件可能不支持模式并返回错误；UIA 调用可能产生应用侧同步效果，超时
  只返回“可能已改变”提示，不重试；遍历预算内无法证明唯一即拒绝，复杂窗口可能
  需更精确 selector；密码/只读字段为工具层拒绝，非系统级沙箱；没有真实模型
  自动调用质量 A/B，也无 macOS/Linux 实测。
- 回滚：删除 platform 新函数/`desktop_interact` 工厂与 gate/CLI/test 接线即恢复
  LH-95 状态；未改变持久化格式/旧工具；无数据迁移。

## 5. 交付结果/验证

- `win32_desktop.dart`：`Win32UiaTarget`/`Win32UiaLookup`/`findWin32UiaTargets`/
  `performWin32UiaAction`、`_Win32UiaSession`（COM 生命周期、bounded walk、
  GetCurrentPattern、Invoke/SetValue、SysAllocString/SysFreeString）；新
  sysAllocString lookup；纯 Dart 数据类型不泄漏 COM 指针。
- `observation_tools.dart`：`createControlledInputTools` 新
  `desktopInteract:false`、`desktopProcessAllowlist` 参数与 `desktop_interact`
  spec/校验/allowlist/窗口重验/审批/isolate lookup/action/结果输出；
  `parseDesktopInputAllowlist`。`chat_bootstrap.dart`/`cli_code_session.dart`/
  `bin/slh_chat.dart` 接 desktop gate + allowlist + v11（仅有效 allowlist）。
- 测试：新 `desktop_input_tools_test.dart` 4 tests + fixture
  `win32_input_probe_window.dart`：
  1) allowlist 合法/畸形；2) 输入参数/非窗口审批前拒绝；3) 真实 UIA invoke
  后 `Invoked 1`、真实 ValuePattern set_value 后 `Edit=UIA hello`、脱敏与
  request/目标检查；4) 拒绝零状态、allowlist 错零审批、歧义 found2、缺失 found0。
  app/CLI 扩展 gate 测试（desktop 无 allowlist 不暴露，allowlist 有效→v11/
  broker/desktop_interact）。
- 全量门禁：**319 测试通过**（domain45/contracts2/adapters214/UI33/app25；
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功）。
  观察：首次紧凑全量 adapters 运行出现一次 transient failure（未捕获足够上下文），
  随后 expanded 与 compact 全量 adapters 均 214 通过；不宣称零 flake。
- 本地提交（未 push/tag）：`<LH96_FEAT_HASH>` —
  `feat: add approved Windows UIA desktop interaction`；随后
  `docs: close LH-96 desktop UIA input batch`。

## 6. 未验证与后续

- 真实 Windows 10 本机标准 Win32 按钮/EDIT 探针、真实 UIA pattern 已测；未用
  Notepad/第三方应用验证（allowlist 行为用探针进程名验证），未测密码/只读/
  disabled/offscreen/自定义 provider 的真实控件路径（代码 fail-closed 但无真实
  fixture 覆盖）；未测 UIA 超时/isolate kill 的真实阻塞控件；未测其他平台。
- 未做真实 cloud/Qwen 自动工具调用审批对话质量 A/B；不把本轮作为完整 C4
  退出/OSWorld 基准。后续如需更广 action/应用级授权/焦点/E2E 证据需另立小步。
