# LH-115 编程助手长程任务卡：真实 offscreen UIA 目标审批前拒绝

> 状态：**已完成（2026-12-21）**。仅测试 fixture/测试/文档；补上 LH-96/98/102
> 长期列为未验证的真实 UIA `CurrentIsOffscreen=true` 目标。使用探针内标准
> Win32 SCROLLBAR 控件的 UIA 滚动按钮 `UpPageButton` 提供真实 offscreen 节点。

## 1. 发现/改动

1. `win32_input_probe_window.dart`：
   - `_child` EDIT baseStyle 去掉 `WS_VSCROLL=0x00200000`，避免3个 EDIT 各自产生
     重复 UIA scrollbar children；
   - 新增独立标准 Win32 `SCROLLBAR` 子控件（x450,y70,w20,h120,id109,
     `SBS_VERT=1` extraStyle）；临时读取 UIA tree 确认真实节点
     `Button name="向上翻页" id="UpPageButton" off=true`（仅诊断打印，已删除）。
2. `desktop_input_tools_test.dart` 新真实测试
   `desktop_interact refuses an offscreen UIA target before approval`：
   - 正常启动探针；allowlist 包含探针进程；broker approvals 计数；
   - 调用 desktop_interact `{hwnd, automation_id:'UpPageButton', action:'invoke'}`；
   - 断言 isError、文本含 `offscreen; no action was performed`、approvals==0
     （preflight target.offscreen 拒绝，不请求审批/UIA动作）。
3. 其余 desktop tests 保持；原3 EDIT/按钮/密码/read-only/disabled/真实 Invoke/
   ValuePattern/预算断言均通过。全量门禁/文档/commit。

## 2. 明确不做

- 不改变生产 UIA/desktop guard（已有 target.offscreen 检查）；不新增工具/
  描述/schema/prompt/依赖。
- 不尝试点击 offscreen 控件；只验证拒绝。无其他平台。

## 3. 成本/风险/回滚

- R1+0；仅测试 fixture 多1个 SCROLLBAR 子控件，移除非必要 EDIT scrollbar style；
  测试仍逐次启动/tearDown kill 探针。无持久化/外网/生产影响。
- 回滚：移除 SCROLLBAR/恢复 EDIT style/新测试即可；生产无变化。

## 4. 交付结果/验证

- fixture 真实 offscreen UpPageButton；新真实测试；定向
  `desktop_input_tools_test.dart -r expanded` 10 tests全过。
- 全量：**336 测试**通过（domain47/contracts2/adapters226/UI36/app25）、
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功；无新依赖。
- 文档：README/AGENTS/roadmap/architecture/quality §4.141。
- 本地提交（未 push/tag）：`<LH115_FEAT_HASH>` —
  `test: cover real offscreen UIA target rejection`；随后
  `docs: close LH-115 offscreen target batch`。

## 5. 未验证与后续

- 仅标准 Win32 SCROLLBAR 的 offscreen UpPageButton；不覆盖自定义 provider 的
  offscreen 语义/第三方应用/其他平台/真实模型质量 A/B；完整 CUA/工程深化待续。
