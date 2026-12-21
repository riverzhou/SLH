# LH-163 编程助手长程任务卡：browser_interact 新增审批后 double_click 选择器动作

> 状态：**已完成（2026-12-21）**。按用户已授权 browser_interact 推进方向，最小
> 切片新增 `double_click(selector)` 动作：仍1..8动作/逐调用审批/隔离临时headless/
> 同源检查/敏感字段拒绝；通过真实CDP两个clickCount=1,2事件序列，无JS注入。

## 1. 生产

- observation_tools browser_interact description新增double_click(selector)，语义
  在schema；description由LH119记录1056→**1080 chars（+24≈6 token本地粗估）**。
- inputSchema action.type enum加`double_click`；selector说明click/double_click/fill。
- `_parseBrowserActions`允许type double_click；只接受type+selector，selector仍
  non-empty≤200/no ASCII controls/sensitive pattern拒绝；fill text规则不变。
- `_describeBrowserAction`新增double_click描述（selector JSON编码/受审批/脱敏）；
  `_browserDoubleClickSelector`复用_browserInspectSelector校验visible/inViewport/
  finite coords，然后CDP `Input.dispatchMouseEvent` pressed/released clickCount1
  再pressed/released clickCount2；仍每次动作后180ms同源检查、counts1..8、原
  timeout/screenshot仅不允许fill语义保持。无JS调用/chrome profile/下载上传剪贴板。
- 无新文件/依赖/存储/网络接口；format151/arch80不变；无R1默认0，只gated工具schema略增。

## 2. 测试

- controlled_input_tools_test真实loopback + headless浏览器:
  `_controlledPage`新增button#dbl `ondblclick`写`double 1`计数与p#dblout；
  既有真实test `browser_interact requires approval before launch and sends approved
  actions`增加double_click#dbl为首动作（共5动作）；断言真实页面结果`double 1`、
  approval 5/5、actions含double_click selector#dbl、其余click/fill/press/Tab/save/
  redaction/同源原证据保持；定向passed。
- 无新增test函数：总测试仍**371**（domain49/contracts2/adapters257/UI38/app25）。

## 3. 成本/风险/回滚

- 小R1仅在browser_interact描述+24字符≈6 token本地粗估，默认broadcast仍gated
  edit+observe+SLH_BROWSER_INTERACT=1；每次double_click仍一次总审批下的精确计划。
- 风险：真实网页自定义onmousedown计数会收到两次按压（标准dblclick语义），
  不保证应用行为；不新增任意JS/坐标/其它按钮/三击/拖动/长按。
- 回滚移除schema enum/parser/描述/CDP helper/测试扩展/文档恢复LH-162。

## 4. 交付结果/验证

- 生产：browser_interact double_click(selector)真实事件证据。
- 全量：**371测试**通过（domain49/contracts2/adapters257/UI38/app25）、format151、
  架构80文件0违规、`flutter analyze`无问题、Windows Release成功。
- 文档：README/AGENTS/roadmap/quality §4.210/本卡。
- 本地提交（未push/tag）：`<LH163_FEAT_HASH>` —
  `feat: add controlled browser double click action`；随后
  `docs: close LH-163 browser double click batch`。

## 5. 未验证与后续

- 仅本机真实headless Chrome/Edge loopback自建页；未验证其它浏览器/平台/真实第三方
  页面/复杂pointer events/触屏/三击/拖动/无障碍语义；不替代真实模型质量A/B；
  Windows-first CUA/工程深化待续。
