# C4 受控输入验收状态与未决边界（截至 LH-138，2026-12-21）

此文档是 ADR 0010 与 roadmap C4 的**现状索引**，不是新增授权或完成声明。
逐轮实现/证据细节见对应 LH 任务卡与 quality §4.121 起；全局基线以 README/
AGENTS/roadmap/quality 实际验证段为准。

## 1. 已交付切片

| 能力 | 授权/入口 | 已证实 | 未证实/不宣称 |
|---|---|---|---|
| 逐调用审批 seam | ADR 0010；domain `SlhInputApprovalBroker`、UI inline panel、CLI 交互 prompt | LH-95…114：无 surface/拒绝/取消/异常/dispose/重叠 fail-closed；pending dispose/cancel 后迟到批准拒绝；handler clear/replace 后旧批准拒绝；UI new session 清理/无 cancel-token/旧 stream 所有权/过期 completer 清理；真实 CLI prompt 单测 | 系统级沙箱/恶意本地脚本；非交互 prompt 暴露；进程电断；真实 OS 原生 UI 全链路端到端 |
| browser_interact（切片 A） | `edit`+`observe`+`SLH_BROWSER_INTERACT=1`；每调用一次审批；v11 prompt | LH-95…136：隔离 headless；click/fill/press（Enter/Tab/Escape，≤8 actions，文本≤2000）；密码/支付/上传下载/敏感字段拒绝；跨域停止；超时/清理；成功 fill 原文在 URL/title/AX 输出脱敏；option `screenshot:true` 仅无 fill click/press 计划，审批后 PNG≤16MiB/≤16384px、附 MessageImage、失败/超时清 artifact；无浏览器 preflight 零审批；LH-128 fake model 下一轮 ToolResultBlock 含 ImageBlock；LH-132 host-only structured→事件→UI 展开工具结果真实 Image.memory 预览（widget test）；selector/域请求边界；LH-135/136 四条浏览器截图路径统一 PNG完整≥33-byte signature/IHDR length13/正尺寸≤16384（helper确定性边界测试+真实正常截图回归） | 不连接用户 profile/浏览器；仅 http(s)；无原始坐标键鼠；无登录态持久；未做真实模型视觉闭环；未手工点验真实 Windows GUI/DPI/长列表；Linux/macOS 行为未在平台质量门验证；无密码/支付/验证码/上传下载/剪贴板/任意 JS |
| desktop_interact（切片 B） | Windows only；`SLH_DESKTOP_INTERACT=1`+`SLH_DESKTOP_ALLOWLIST`；每调用一次审批 | LH-96…130：显式 top-level hwnd + allowlist + 精确唯一 UIA selector（tab等ASCII控制字符pre-approval拒绝）；Invoke/ValuePattern.SetValue；密码/只读/禁用/offscreen/歧义/预算截断/非 Windows fail-closed；最小化审批前/批准后/平台边界保护；批准后标题/位置/进程变化重验（最小化/标题有真实探针测试）；真实 Win32 长标题有界审批；真实 UIA offscreen scrollbar 按钮拒绝；屏幕风格探针敏感控件真实测试 | 仅 Windows；只有 Invoke/SetValue，无 Toggle/Selection/Scroll/Expand 等更多 pattern；无原始键鼠坐标；未操作真实第三方应用全链路；无桌面截图；其他平台未实现 |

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

## 3. 仍需用户明确确认才可推进的边界（记录，不越权）

1. 把 C4 扩展到 macOS/Linux 的同等浏览器/桌面自动化验收（需对应机器/工具链
   与平台安全模型；当前只有 Windows 实际构建/测试）。
2. 更丰富桌面动作（UIA Toggle/Selection/Scroll/Expand、更多 provider 兼容）
   或任意桌面截图（新的权限/隐私威胁模型/ADR 范围）。
3. 任何原始键鼠坐标输入、连接日常浏览器/用户 profile、保存登录态或 profile、
   自动下载/上传/剪贴板/密码管理器交互（超出当前最小授权切片；ADR 0010 已
   拒绝作为第一批）。
4. 完整 CUA/更高级长任务、子代理深化、C6 可选插件/安装、跨平台发布等；仍按
   roadmap 各自候选/决策点，不因自动化目标而默认为已授权。

## 4. 当前结论

- C4 的已确认 A/B 受控输入切片在 Windows 上有真实实现、逐调用审批、边界测试
  与回归证据；仍不是“完整 CUA”完成，也不是跨平台发布完成。
- 截至 LH-138，在已确认 C4 AB 切片内的受控浏览器/UIA 输入、失败清理、审批边界、
  截图校验与 UI host-only 展示及其邻接加固已落地并保持全绿（355 tests）。
- **需要用户确认的阻塞边界（round 73）**：继续推进下一项 roadmap 实质能力
  （macOS/Linux 同等 CUA 验收、更多 UIA actions/桌面截图、原始坐标键鼠/用户
  browser profile/登录态/剪贴板下载上传权限、C5 更高级长任务/压缩/回放、C6
  插件或跨平台发布）超出已确认 C4 AB 切片；按照 AGENTS/roadmap 必须先获得
  用户逐项确认/设计决策，不能自动开工。请用户从 §3 中选择并确认范围。
- 在收到新确认前，不新增代码/权限/依赖；不把本轮状态记录当新授权。
