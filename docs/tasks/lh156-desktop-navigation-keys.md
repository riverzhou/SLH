# LH-156 编程助手长程任务卡：desktop_send_key 扩展有界编辑/导航键

> 状态：**已完成（2026-12-21）**。既有 gated desktop_send_key 的 key enum 从
> Enter/Tab/Escape 扩至另加 Backspace/Delete/Left/Right/Up/Down/Home/End；仍仅
> 单键 WM_KEYDOWN/UP PostMessage 到显式允许窗口，逐调用审批/窗口重验/无修饰键。

## 1. 改动

- `win32_desktop_key.dart` virtualKey switch 增 Backspace0x08/Delete0x2E/Left0x25/
  Up0x26/Right0x27/Down0x28/Home0x24/End0x23；原键保持。
- observation_tools desktop_send_key description/enum与校验允许上述；invalid key
  error `key is not an allowed single key.`；schema仍单key无modifiers/无text；
  审批/窗口重验/allowlist/无全局输入不变；无新工具/文件/依赖/存储/网络/app变化；
  format151/架构80不变。

## 2. 测试

- fixture WM_KEYDOWN状态增加上述key名称映射。
- 旧真实test invalid F5期望更新为not an allowed single key，Enter/Tab证据保持。
- 新真实Windows test `desktop_send_key supports approved editing and navigation
  keys`：desktopRawKeys true find desktop_send_key；依次批准Backspace/Delete/Down/
  Home→success key输出正确、真实UIA tree状态依次Key Backspace1/Delete2/Down3/
  Home4；requests4 last actions含press key Home；定向passed。
- 新增1 test：adapters255→**256**，总测试369→**370**；format151、架构80不变。

## 3. 成本/风险/回滚

- 同一gate/工具多8 enum值/description略增；仍单个虚拟键，无修饰/文本/坐标/全局
  hook/焦点/激活；无依赖/存储/网络。
- PostMessage可被目标app忽略；不保证真实控件行为；仅窗口回调证据。
- 回滚移除8映射/枚举/校验/新test/文档恢复LH-155。

## 4. 交付结果/验证

- 生产：desktop_send_key更广但仍有界编辑/导航单键。
- 测试：真实probe四新键状态+原Enter/Tab与invalid。
- 全量：**370 测试**通过（domain49/contracts2/adapters256/UI38/app25）、
  format151、架构80文件0违规、`flutter analyze`无问题、Windows Release成功。
- 文档：README/AGENTS/roadmap/quality §4.195。
- 本地提交（未 push/tag）：`<LH156_FEAT_HASH>` —
  `feat: extend approved Windows single-key navigation`；随后
  `docs: close LH-156 desktop navigation keys batch`。

## 5. 未验证与后续

- 仅自建WndProc窗口；未验证真实第三方app/真实焦点控件/键盘布局/IME/修饰组合/
  alt-tab/system keys/全局输入/高DPI/其它平台/真实模型A/B；Windows-first CUA待续。
