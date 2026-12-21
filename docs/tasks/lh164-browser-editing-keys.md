# LH-164 编程助手长程任务卡：browser_interact press 扩展有界编辑/导航键

> 状态：**已完成（2026-12-21）**。按已授权browser_interact方向，在既有
> press(key Enter/Tab/Escape)上增加 Backspace/Delete/Left/Right/Up/Down/Home/End；
> 仍1..8动作/逐调用审批/同源/敏感拒绝；CDP只发送有界单键down/up无文本修改/JS调用。

## 1. 生产

- observation_tools browser_interact description 1080→**1125 chars（+45≈11 token
  本地粗估）**；schema press.key enum新增Backspace/Delete/Left/Right/Up/Down/Home/End；
  parser whitelist同；其它click/double_click/fill/unknown key规则保持。
- `_browserPressKey`显式映射：Backspace key/code Backspace vk8；Delete vk46；
  Left→ArrowLeft37；Right→ArrowRight39；Up→ArrowUp38；Down→ArrowDown40；Home36；
  End35；Enter/Tab/Escape保持；text仅Enter `\r`，其余null；CDP keyDown/keyUp
  windowsVirtualKeyCode/nativeVirtualKeyCode；无新文件/依赖/存储/网络/接口；
  format151/arch80不变。

## 2. 测试

- controlled_input_tools_test真实loopback/headless `_controlledPage`新增input#keyfocus
  onkeydown累积window.keys数组并更新p#keyout；既有真实print approval测试动作扩为
  8/8：double_click#dbl→click#keyfocus→press Right→press Backspace→click#inc→
  fill#name Ada→press Tab→click#save；断言真实页面可访问性结果
  `ArrowRight,Backspace`、8/8 approval、actions含press key Right/Backspace，
  原double1/saved redaction/Tab/fill/press/同源证据保持；定向passed。
- 无新增test函数：总测试仍**371**（domain49/contracts2/adapters257/UI38/app25）。

## 3. 成本/风险/回滚

- 小R1描述+45 chars≈11 token本地粗估；原browser_interact默认关闭/gated edit+observe+
  SLH_BROWSER_INTERACT=1与逐调用审批保持；仍无任意JS/文本输入/修饰组合/坐标键鼠。
- 风险：实际网页编辑/焦点语义取决于页面；不保证应用行为；仅真实自建页2新键证据。
- 回滚移除enum/parser映射/描述/test页与动作扩展/文档恢复LH-163。

## 4. 交付结果/验证

- 生产：browser_interact press新增8个有界编辑/导航键。
- 全量：**371测试**通过（domain49/contracts2/adapters257/UI38/app25）、format151、
  架构80文件0违规、`flutter analyze`无问题、Windows Release成功。
- 文档：README/AGENTS/roadmap/quality §4.211/本卡。
- 本地提交（未push/tag）：`<LH164_FEAT_HASH>` —
  `feat: extend controlled browser press keys`；随后
  `docs: close LH-164 browser editing keys batch`。

## 5. 未验证与后续

- 仅本机真实headless Chrome/Edge loopback自建页；未验证其它浏览器/平台/真实第三方/
  IME/组合键/系统键/完整键盘语义/真实模型A/B；Windows-first CUA/工程深化待续。
