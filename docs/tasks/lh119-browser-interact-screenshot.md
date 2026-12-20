# LH-119 编程助手长程任务卡：browser_interact 可选审批后截图

> 状态：**已完成（2026-12-21）**。为受控浏览器输入新增 opt-in `screenshot:true`：
> 审批后执行 click/press 动作、抓取有界 PNG 临时 artifact 并附带 image content；
> 仅允许无 fill 的计划，避免截图泄露输入文本。默认 false 保持旧输出零 image。

## 1. 行为/接口设计（R1/R5）

- `browser_interact` schema 增可选 bool `screenshot`（默认 false）；description
  831→1056 chars（+225，约56 token 本地粗估）+ 原 v11 prompt stable 不变；
  gate 开才注入，默认关闭零新注入。新 schema bool/description 约+130 chars
  （约33 token 本地粗估）。
- 校验（审批前，无效不发浏览器/零审批）：
  - `screenshot` 非 null 非 bool → `screenshot must be a boolean.`；
  - `screenshot:true` 且存在 `fill` action → `screenshot cannot be combined with
    fill actions; the screenshot could reveal entered text. Use click/press only
    or omit screenshot.`。
- 审批 plan：仅 screenshot:true 时 request.actions 增
  `capture one PNG screenshot after all actions (click/press plan only)`，一次审批
  授权动作+抓图；默认 false 审批文案不变。
- 批准后执行：`_runApprovedBrowserInteract(..., screenshot: bool)` 在动作、最终
  location/AX outline 后调用 `_captureInteractScreenshot(_CdpClient)`：
  `Page.captureScreenshot {format:png,fromSurface:true}`；base64 解码；
  `_hasPngSignatureAndHeader` 验证 PNG、原始 ≤16MiB、宽高>0 且每轴≤16384；
  写系统临时 `slh_browser_screenshots/interact_<utc stamp>_<pid>_<32bit nonce>.png`
  （Random.secure，避免并发覆盖；失败清自身文件）；返回 bytes/path/width/
  height/sha256；失败抛出受控错误说明动作可能已完成后抓图失败，提示重新观察。
- 成功输出（仅 screenshot:true）：旧 final URL/title/AX/fill redaction 保留，增
  screenshot:/screenshot bytes:/width:/height:/sha256: 行，并说明截图 content
  untrusted、仅批准动作+抓图；`SlhToolResult.images` 附 MessageImage(PNG，
  name=`interact_*.png`)；≤12000 输出截断沿用。默认 false 文本完全保持旧样
  （仍含 no screenshot was taken，images 空）。
- 不新增依赖（复用 dart:convert/dart:math/sha256）、不新增工具/权限/存储；
  截图只保存系统临时 artifact，不写 workspace，不持久化会话/图像；抓图失败
  不谎报成功图；无坐标键鼠/无 JS。

## 2. 测试/证据

- 新真实测试 `browser_interact captures an approved screenshot without fill
  actions`（本机 Chrome/Edge 可用）：
  - 本地 HTTP 页；broker 捕获 request 返回 approved；click #inc + screenshot:true；
  - result.isError=false、1/1 actions、screenshot bytes/sha256 行、无
    `no screenshot was taken`；request.actions 含 capture one PNG screenshot；
  - 输出 screenshot 路径文件存在且字节等于 result.images.single.bytes；PNG
    signature bytes 对比、mediaType=image/png、name interact_*.png；
  - 测试 finally delete 自身临时截图 artifact。
- 既有 validation cases 增 `screenshot:'yes'` 与 `screenshot:true + fill` 两例：
  isError、指定错误文本、approvals0。
- 原首次成功/脱敏/query 编码/跨域/取消/超时等测试保持；定向两 tests passed。

## 3. 成本/风险/回滚

- R1 +225 description chars + bool schema（仅 gate 开）；运行成本仅 opt-in 时
  一次 CDP screenshot+PNG temp write（≤16MiB）；PNG image token 粗估沿用
  MessageImage ~1200/图（仅请求时）。无新依赖/权限/持久化。
- 风险：截图可能包含页面敏感内容，故必须逐次审批 plan 含抓图、禁止 fill 计划、
  仅 click/press；仍可能是登录态页面截图（无 cookies/持久 profile；隔离临时
  profile 一般未登录），截图 content 视为 untrusted，写入系统临时目录。
- 回滚：移除 screenshot schema/描述/校验/审批行/抓图 helper/结果 images 与新测试
  恢复 LH-118；默认 false 旧行为无变化。

## 4. 交付结果/验证

- 生产：`observation_tools.dart` screenshot flag/schema/description、pre-approval
  validation、plan、bounded PNG capture/temp artifact/result image+evidence。
- 测试：新真实 screenshot test + 两 validation cases；定向通过。
- 全量：**339 测试**通过（domain47/contracts2/adapters229/UI36/app25）、
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.145。
- 本地提交（未 push/tag）：`<LH119_FEAT_HASH>` —
  `feat: add optional approved screenshots to browser interactions`；随后
  `docs: close LH-119 browser interaction screenshot batch`。

## 5. 未验证与后续

- 真实本地 headless click-only 截图路径已验证；未做真实模型视觉闭环/UI 截图展示/
  密码或敏感页面截图语义审核/跨平台浏览器；截图不 OCR、不自动附后续轮次。
  完整 CUA/工程深化待续。
