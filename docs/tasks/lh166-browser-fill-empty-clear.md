# LH-166 编程助手长程任务卡：browser_interact fill 空字符串清除可编辑字段

> 状态：**已完成（2026-12-21）**。允许既有fill的text为0..2000；text空时选中
> 现有文本后发送内部固定Backspace清除，不注入其他文本；password/敏感/readOnly/
> disabled拒绝保持，审批仅显示`<redacted: 0 chars>`，截图仍不能与fill组合。

## 1. 生产

- observation_tools browser_interact description1214→**1224 chars（+10≈3 token
  本地粗估）**；schema fill.text去“Non-empty”限制，maxLength2000/描述0..2000空清除；
  parser去除rawText.isEmpty拒绝，仍String≤2000/no NUL；错误文案更新；
  `_browserFillSelector`选中已有text后，text空发送内部固定CDP Backspace keyDown/up
  （vk8）清除，否则Input.insertText原逻辑；不新增外部文本输入键/modifier/JS；
  password/sensitive/editable/disabled/readOnly校验/截图禁止fill保持；
  无新文件/依赖/存储/网络/接口；format151/arch80不变。

## 2. 测试

- controlled_input_tools_test真实loopback页面 #name增加oninput写p#clearout；
  新真实浏览器test `browser_interact fill empty clears an editable field without
  exposing text`：批准fill#name text=''→真实页面输出`value:`（无value:old）、1/1
  actions、审批actions仅fill selector+`<redacted: 0 chars>`；定向passed。
- 原真实审批/输入double/Right/Backspace/scroll/fill Ada测试重跑passed。
- 新增1 test：adapters257→**258**，总测试371→**372**；format151/架构80不变。

## 3. 成本/风险/回滚

- 小R1描述+10 chars≈3 token本地粗估；填充/清除仍逐调用审批计划/敏感拒绝；
  clear只对editable/非密码/非敏感/非readonly/非disabled，无新权限/依赖。
- 风险：真实网站oninput/change校验/自定义contenteditable行为可能不同；不清除
  浏览器历史/不绕过敏感字段；不保证应用行为。
- 回滚恢复non-empty校验/原Input.insertText调用/页面oninput与新test/文档。

## 4. 交付结果/验证

- 生产：browser_interact fill空字符串清除真实可编辑字段（审批/输出脱敏）。
- 全量：**372测试**通过（domain49/contracts2/adapters258/UI38/app25）、format151、
  架构80文件0违规、`flutter analyze`无问题、Windows Release成功。
- 文档：README/AGENTS/roadmap/quality §4.215/本卡。
- 本地提交（未push/tag）：`<LH166_FEAT_HASH>` —
  `feat: allow approved browser fill to clear editable fields`；随后
  `docs: close LH-166 browser clear field batch`。

## 5. 未验证与后续

- 仅本机真实headless Chrome/Edge loopback自建input；未验证其它浏览器/平台/真实
  第三方/React受控组件/contenteditable/IME/change事件/真实模型A/B；Windows-first
  CUA/工程深化待续。
