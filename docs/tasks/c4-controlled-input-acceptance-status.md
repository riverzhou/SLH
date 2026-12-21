# C4 受控输入验收状态与未决边界（截至 LH-176，2026-12-21）

此文档是 ADR 0010 与 roadmap C4 的**现状索引**，不是新增授权或完成声明。
逐轮实现/证据细节见对应 LH 任务卡与 quality §4.121 起；全局基线以 README/
AGENTS/roadmap/quality 实际验证段为准。

## 1. 已交付切片

| 能力 | 授权/入口 | 已证实 | 未证实/不宣称 |
|---|---|---|---|
| 逐调用审批 seam | ADR 0010；domain `SlhInputApprovalBroker`、UI inline panel、CLI 交互 prompt | LH-95…114：无 surface/拒绝/取消/异常/dispose/重叠 fail-closed；pending dispose/cancel 后迟到批准拒绝；handler clear/replace 后旧批准拒绝；UI new session 清理/无 cancel-token/旧 stream 所有权/过期 completer 清理；真实 CLI prompt 单测 | 系统级沙箱/恶意本地脚本；非交互 prompt 暴露；进程电断；真实 OS 原生 UI 全链路端到端 |
| browser_interact（切片 A） | `edit`+`observe`+`SLH_BROWSER_INTERACT=1`；每调用一次审批；v11 prompt | LH-95…136：隔离 headless；click/fill/press（Enter/Tab/Escape，≤8 actions，文本≤2000）；密码/支付/上传下载/敏感字段拒绝；跨域停止；超时/清理；成功 fill 原文在 URL/title/AX 输出脱敏；option `screenshot:true` 仅无 fill click/press 计划，审批后 PNG≤16MiB/≤16384px、附 MessageImage、失败/超时清 artifact；无浏览器 preflight 零审批；LH-128 fake model 下一轮 ToolResultBlock 含 ImageBlock；LH-132 host-only structured→事件→UI 展开工具结果真实 Image.memory 预览（widget test）；selector/域请求边界；LH-135/136 四条浏览器截图路径统一 PNG完整≥33-byte signature/IHDR length13/正尺寸≤16384（helper确定性边界测试+真实正常截图回归） | 不连接用户 profile/浏览器；仅 http(s)；无原始坐标键鼠；无登录态持久；未做真实模型视觉闭环；未手工点验真实 Windows GUI/DPI/长列表；Linux/macOS 行为未在平台质量门验证；无密码/支付/验证码/上传下载/剪贴板/任意 JS |
| desktop_interact（切片 B） | Windows only；`SLH_DESKTOP_INTERACT=1`+`SLH_DESKTOP_ALLOWLIST`；每调用一次审批 | LH-96…130：显式 top-level hwnd + allowlist + 精确唯一 UIA selector（tab等ASCII控制字符pre-approval拒绝）；Invoke/ValuePattern.SetValue；密码/只读/禁用/offscreen/歧义/预算截断/非 Windows fail-closed；最小化审批前/批准后/平台边界保护；批准后标题/位置/进程变化重验（最小化/标题有真实探针测试）；真实 Win32 长标题有界审批；真实 UIA offscreen scrollbar 按钮拒绝；屏幕风格探针敏感控件真实测试 | 仅 Windows；只有 Invoke/SetValue，无 Toggle/Selection/Scroll/Expand 等更多 pattern；无原始键鼠坐标；未操作真实第三方应用全链路；无桌面截图；其他平台未实现 |


### 1.1 LH-139～LH-152 状态增量（Windows-first）

- LH-139/140/142/143：desktop_interact 扩展 toggle、select、expand/collapse、
  add_to_selection/remove_from_selection；真实 Win32 checkbox/radio/multiselect
  ListBox/ComboBox probe证据（expand后重复代理限制/未证实collapse转换已如实记录）。
- LH-144/145/146/147/149：只读 desktop_screenshot（PrintWindow/BitBlt→PNG temp
  artifact+MessageImage），真实probe多色像素解码/最小化/stale hwnd拒绝/负x有符号RECT/
  四并发唯一名；未验证真实第三方/硬件加速/受保护/高DPI/多屏视觉质量。
- LH-150/151/152：desktopInteract gate 开启时 app 增加 desktop_send_key
  （Enter/Tab/Escape PostMessage单键）、desktop_click（client坐标绑定范围一次左键
  PostMessage）、desktop_type_text（1..200可打印文本WM_CHAR、审批与输出脱敏）；
  逐调用审批/allowlist/窗口重验/拒绝零消息；真实WndProc probe证据；不支持文本
  任意组合/剪贴板/IME/全局钩子/真实光标/右键中键/拖动/任意坐标/其它平台。
- LH-148：Win32 ListBox代理不暴露ScrollPattern，scroll调查未实现并已回滚，不宣称支持。
- 最新基线：367 tests/domain49/contracts2/adapters253/UI38/app25；format151/arch80；
  Windows Release成功（LH-152，见quality §4.188）。

- LH-153～155：desktop_click 增可选 left/right/middle 同审批；新增 desktop_drag
  （客户端起终点四坐标、PostMessage move/down/held move/up）；desktop_scroll
  （ClientToScreen + PostMessage WM_MOUSEWHEEL ±120 单格 up/down）；均为
  desktopInteract gate 下的有界消息，真实 WndProc 回调证据；不使用未支持的
  UIA ScrollPattern；不支持多采样轨迹/速度/滚轮横向/全局系统输入，也不保证
  真实第三方 app 行为。- LH-156：desktop_send_key 键枚举扩展 Backspace/Delete/Left/Right/Up/Down/Home/End；
  真实WndProc状态四新键证据，仍单键审批/无modifiers/全局输入。
- LH-157：desktop_click optional double_click仅left，真实WM_LBUTTONDBLCLK状态证据；
  LH-159：desktop_scroll横向left/right WM_MOUSEHWHEEL；LH-158：CLI gating回归
  确保raw工具无allowlist零暴露/gated全暴露。
- LH-160：Windows真实probe teardown改taskkill /T /F整树清理并新增窗口消失回归；
  round98后再次只读检查无遗留SLH probe。
- LH-161/162：project_checks temp retry/background kill teardown、workspace后台job
  有界轮询/kill teardown、真实LSP temp retry；高负载下仍有偶发timeout记录（quality §4.207-4.209）。
- LH-163/164/165：browser_interact真实headless新增 double_click(selector) CDP
  clickCount1/2、press编辑/导航键、scroll_down/up(selector) ±120 mouseWheel；真实
  自建页double1/ArrowRight,Backspace/scrollTop证据；仍审批/同源/敏感拒绝/无JS调用。
- LH-166：browser_interact fill text空字符串清除可编辑字段（固定Backspace，
  password/sensitive/readOnly拒绝保持；审批redacted0 chars；真实input值验证）。
- LH-167：code_navigation真实LSP fixture teardown重试；属测试稳定性不属于产品能力。
- LH-168：observation_tools_test/preset-server真实测试清理retry扩至60×100ms；
  属测试稳定性，不改变任何生产能力/断言；真实高负载偶发timeout风险仍保留。
- LH-169：desktop_send_key新增Space vk32，真实WM_KEYDOWN/WM_CHAR空格状态证据；
  LH-170：browser_interact press新增Space（CDP key ' ' /code Space/vk32），真实
  onkeydown StaticText Space；仍审批/同源/敏感拒绝。
- LH-171：browser_interact press新增PageUp/PageDown vk33/34，真实自建页
  Space,PageDown onkeydown证据；仍审批/同源/敏感拒绝/有界键集合。
- LH-172：browser_interact scroll_left/right(selector)横向CDP mouseWheel deltaX∓120，
  真实自建页正scrollLeft与审批计划证据；仍审批/同源/敏感拒绝/1..8上限。
- LH-173：desktop_send_key新增PageUp/PageDown/Insert vk33/34/45；真实fixture
  WM_KEYDOWN状态证据；仍单键审批/无全局输入。
- LH-174：browser_interact新增right_click(selector) CDP right mouse pressed/released；
  真实自建button#ctx contextmenu事件context1；仍审批/同源/敏感拒绝/1..8上限。
- LH-175：browser_interact新增hover(selector) CDP mouseMoved无点击；真实自建
  button#hov mouseover hovered1；仍审批/同源/敏感拒绝/1..8上限。
- LH-176：browser_interact新增drag(selector,to_selector)：两端scrollIntoView后
  无滚动重读真实bounds/finite coords，CDP move/down/moves/release；真实自建div
  dragged1；仍审批/同源/敏感拒绝/1..8上限；仅viewport内两目标。
- 最新基线更新：**372 tests**（domain49/contracts2/adapters258/UI38/app25）、
  format151、架构80、analyze/Windows Release成功（LH-176，quality §4.238）。

## 2. ADR 0010 验收门对照（截至本轮）

- **本地真实 headless 测试页**：已交付（LH-95…101/119：真实 Chrome/Edge、click/fill/Tab/
  Escape/Save、原只读工具保持、同源 query 编码脱敏、截图 PNG/证据）；不把
  Windows 结果当其他平台。
- **拒绝/取消/超时/缺审批面/开关关闭零执行、零暴露/提示**：逐调用/UI/domain
  测试覆盖；真实浏览器 hung page timeout 与代理拒绝；浏览器无 executable
  preflight 新覆盖；最真实在当前能力范围内已有可复核证据，仍不声称恶意
  模型/本地脚本的系统级隔离。
- **多动作/字符/时间/selector/跨域/清理/无用户 profile/秘钥**：有真实/边界
  测试；敏感字段拒绝；值/填充 redaction；无 workspace 写入。无真实敏感页面
  截图语义审核、无真实第三方登录态验证。
- **模型/工具事件、UI 与 CLI 审批交互测试、prompt 成本/回滚**：UI/CLI/domain
  tests + R1 描述/资产记录已有；LH-119 description 831→1056 chars；LH-128
  fake model 请求快照证明 gateway 将真实审批截图放入 ToolResultBlock
  ImageBlock（不宣称真实视觉模型理解）；LH-132 host-only structured→事件→
  UI 展开工具结果真实 Image.memory 预览的 widget test（不宣称真实 GUI 手工
  点验）；未做本轮新模型质量 A/B。
- **Windows 真机仅证明 Windows；macOS/Linux 另需对应实测**：仍成立；
  desktop_interact 仅 Windows；browser_interact 未做 macOS/Linux 实测；不得
  将 Windows 通过当跨平台验收。

## 3. 用户确认后的边界状态（2026-12-21，round 76）

用户明确回复：**“macos/linux的验收先放一放，先把windows版做好。其他全部确认推进。
恢复目标，继续自动执行。”**

1. **暂缓**：macOS/Linux 的同等浏览器/桌面自动化验收（对应机器/工具链/平台安全
   模型仍未实测；不越权声称其他平台完成）。
2. **已确认、Windows-first 优先推进**：更丰富 Windows 桌面动作（本轮先做 UIA
   Toggle，随后 Selection/Scroll/Expand/更多 provider 兼容）、Windows 桌面截图等；
   新动作/截图仍须设计最小切片、边界/测试/文档/审查并逐调用审批。
3. **已确认推进**：原始键鼠坐标输入、Windows 用户日常浏览器 profile/登录态保存、
   下载/上传/剪贴板/密码管理器等此前未授权能力；必须先写/更新 ADR、明确新权限
   与威胁模型、默认关 gate、逐调用审批/资源上限/回滚，不得静默放宽现有工具；
   未设计/实现前仍不宣称已有能力。
4. **已确认推进**：完整 Windows-first CUA、更高级长任务、子代理深化、结构化
   压缩/事件回放、C6 可选插件/安装、发布等；按 roadmap 每项候选仍先设计/ADR/
   验证，保持质量门，不把确认等同已实现。跨平台发布仍受 macOS/Linux 暂缓约束。

## 4. 当前结论

- C4 的已确认 A/B 受控输入切片在 Windows 上有真实实现、逐调用审批、边界测试
  与回归证据；仍不是“完整 CUA”完成，也不是跨平台发布完成。
- 截至 LH-176，Windows-first 已新增 UIA 多动作、desktop_screenshot 与受控
  desktop_send_key/desktop_click/desktop_type_text/desktop_drag/desktop_scroll（仍为有界消息输入，
  不保证app行为或完整真实输入）；当前完整门见 quality §4.238。
- **round 73 的阻塞已由用户 round 76 明确确认解除**：macOS/Linux 验收暂缓，
  Windows-first；其他方向全部确认推进（详见 §3）。后续按已授权范围继续选择
  Windows 最高优先级小步，先设计/ADR/边界测试/文档/本地提交；跨平台仍未验收。
