# ADR 0011：Windows 剪贴板受控访问边界（Proposed，尚未实现）

> 日期：2026-12-21。状态：**Proposed**。用户已授权 Windows-first 剪贴板方向；
> 本 ADR 先记录最小只读切片的权限/数据边界与未决验收条件，不把授权当已实现。

## 背景

剪贴板是 Windows 会话级共享状态，可能含密码、令牌、个人数据、图片、文件和
延迟渲染对象。它与受控窗口输入不同：没有独占的目标 hwnd/进程 allowlist。
读取会把外部数据带入模型上下文，写入会改变用户其它应用可见状态；任意测试或
自动工具都不能先读/覆盖真实剪贴板来“验证成功”。

## 提议的最小只读切片（尚未实现）

1. 只在 Windows；新增显式默认关闭 gate `SLH_DESKTOP_CLIPBOARD=1`，并复用
   `SLH_CODE_MODE=edit`、`SLH_OBSERVE=1` 与 `SLH_DESKTOP_INTERACT=1` 及有效
   desktop allowlist 的既有启用条件；不因 gate 自动读取/轮询。
2. 首切片只提供 `desktop_clipboard_read`，无 write/clear/history/monitor/图片/
   文件列表/上传功能。schema 无内容选择器，最多输出 N≤4000 UTF-16 code units；
   固定 `CF_UNICODETEXT`，不支持的格式明确 empty/unsupported，不猜编码。
3. 每次调用必须逐调用 `SlhInputApprovalRequest`：toolName 固定、target 只写
   “Windows clipboard Unicode text”，actions 明示“read up to N characters as
   untrusted data”和“no write/clear/persist”，审批显示不预读内容。拒绝/取消/
   无审批面/会话 dispose 前不调用 OpenClipboard。
4. 批准后读取：OpenClipboard(nullptr) 有界重试（如≤5×50ms），GetClipboardData
   (CF_UNICODETEXT) 后用 GlobalLock/GlobalSize 检查上限，读至 N 或 NUL；
   不触碰 GlobalLock 之外的 Handle；所有成功/异常/超时路径 GlobalUnlock/
   CloseClipboard。线程阻塞需有界隔离，不能占 UI；超时/取消不宣称已清空系统
   剪贴板内容。若无法保证清理则不保留副本。
5. 返回文本标注 untrusted observed data；不打印/写日志/落盘；不自动加入
   working_set/settings/checkpoint；不通过 redaction 假装可安全处理未知秘密，
   secret 由用户避免放入共享剪贴板；审批前不预览。截断遵守 UTF-16 surrogate
   boundary并明确 truncated/总长度未知。只返回文本，不输出文件路径/凭据。
6. 不改变 browser_interact 对剪贴板/上传下载的拒绝；不把剪贴板
   用于绕过 password/readOnly/desktop_interact 限制；无系统级沙箱声明。

## 权限/成本/回滚（预估）

- R1 默认 0：新工具只在显式 gates 开时注入，description 控制数百字符内，schema
  一个空对象或仅 optional max_chars；无新依赖/存储/网络；每次读需审批。
- rollback 删除工具/gate/composition 接线/平台文件；无数据迁移。
- 不新增 provider/模型/路由。

## 未决验收点（实现前必须解决）

- **真实成功测试不能读写用户共享剪贴板**。需先设计可隔离的 Windows clipboard
  验证环境/专用一次性会话或明确的测试夹具所有权方案；本机开发者真实剪贴板不得
  作为测试输入/恢复对象。纯内存 parser 单测不替代真实 Win32 证据。
- 需证明 OpenClipboard 竞争/占用、GlobalLock/GlobalSize 畸形/超大、空/缺失
  CF_UNICODETEXT、截断代理对、超时清理（不留下锁/泄漏）均安全。
- 写出/剪贴板历史/图像/文件/浏览器 profile/login/upload/download 等后续各自
  需更窄 ADR/切片与真实第三方证据；不能随只读切片一起默认开放。
- 未解决窗口站/会话隔离前，不进入生产代码；用户授权不等于跳过此验收要求。

## 结论

记录剪贴板设计的用户意图、最小只读范围、缺省关闭/逐调用审批/数据不落盘与
测试隔离的硬问题。状态 Proposed；当前仓库未实现 clipboard 工具，不声称该方向
已交付或可测试全部满足。
