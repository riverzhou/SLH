# LH-256 编程助手长程任务卡：Trace 查看器真实桌面走查（受阻）

> 状态：**受阻（2026-12-21）**。尝试对 Release app 做真实 Windows 桌面交互/
> 截图走查；CUA capabilities 显示 Windows/session unlocked/accessibility+
> screenRecording 可用但 `systemInput:false`。请求访问已构建的
> `apps/slh_app/build/windows/x64/runner/Release/slh_app.exe` 时收到
> `APP_ACCESS_TIMED_OUT`：Computer Use 的应用访问审批等待超时，未授予访问。

## 1. 尝试与结果

- 先读取 computer-use 安全说明、确认能力；未使用 shell/脚本合成 UI 输入或
  启动/操作窗口。
- 调用 `cua.getApp(<Release exe path>)` 请求访问自己构建的 SLH app；返回
  `APP_ACCESS_TIMED_OUT`（Approval request for "Super Light Harness" timed out
  without a user response, access not granted）。规则要求不得自行重试该
  Computer Use 应用，改用非 CUA 途径或告知用户等访问许可。
- 所以本轮**未启动/未操作真实桌面窗口、未取得真实桌面截图**，也未修改
  用户/app 设置；只保留自动化的 widget/app loader 测试证据（LH-250–252）。
  尚无真实桌面手工走查，不把 widget 渲染说成真实桌面验证。

## 2. 下一步/回滚

- 若用户愿意：重新允许 Computer Use 对该 app 的访问，之后再走查设置→查看
  Trace 元数据→输入本地测试 trace 路径→只读加载/取消/错误路径→关闭；
  或用户手动启动 Release app 按相同步骤查看。未获得许可前不重试 CUA 访问。
- 本轮仅记录受阻/文档更新，无生产/测试/依赖改动；沿用 LH-254 全量通过
  509/adapters304/format191/arch99 基线，不重跑全量门。仍等待 ADR0014
  确认，不进入真实插件执行。
- 回滚：移除本卡/quality记录即回 LH-255。

## 3. 验证与提交

- 文档提交（未 push/tag）：`6b963b2` —
  `docs: record trace viewer desktop walkthrough access timeout`；无生产/测试改动。
