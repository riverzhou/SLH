# LH-148 调查记录：Win32 ListBox UIA 代理不暴露 ScrollPattern（未实现）

> 状态：**调查完成，代码已回滚，未增加 scroll 动作**。Windows-first 本轮尝试
> 给 desktop_interact 添加 `scroll_down`/`scroll_up`（UIA_ScrollPatternId10003，
> ScrollPattern.Scroll slot3），在真实 multiselect Win32 LISTBOX 探针上被
> `Matched UIA element does not expose ScrollPattern` 拒绝。不弱化 fail-closed、
> 不提交未验证动作。

## 1. 尝试（全部已从工作树恢复，未提交生产改动）

- 设想：窗口 overflow ListBox automation_id113 control_type List；fixture加
  额外30项 Probe Row；ScrollAmount LargeIncrement3/LargeDecrement0/NoAmount2，
  ScrollPatternId10003，getPattern后slot3调用Int32(Pointer,Int32,Int32)。
- 真实测试结果：desktop_interact 返回 isError，原因
  `desktop_interact failed: Matched UIA element does not expose ScrollPattern
  (HRESULT 0x00000000); no action was performed.`
- 结论：该标准 Win32 ListBox UIA proxy 不提供 ScrollPattern（可能通过旧MSAA
  ScrollBar/其它接口工作）；不能拿现有探针作为已实现 scroll 的真实证据。
  候选需另找唯一且支持 ScrollPattern 的控件/重新设计 RangeValue/scrollbar
  语义后再做；不要宣称已支持 scroll。
- 已用 `git restore` 恢复四个被试验修改的文件；工作树无本尝试代码残留；
  HEAD仍 `e9ae31e`（LH-147）。无生产/测试/依赖变化。

## 2. 证据/限制

- 证据：本轮定向 test 输出（临时未入库）显示上述 HRESULT/缺 pattern 错误；
  详细信息本文记录，quality §4.184。
- 未修改production/test最终状态；未跳过或禁用任何已存在测试；现有质量门
  基线仍为 LH-147 后 **363 测试**（见 quality §4.183），format148/
  架构77；本轮未重跑全量，因为最终树等同已全绿HEAD。
- 后续若继续 scroll：先选支持控件（例如支持ScrollPattern的标准控件/浏览器
  页面等）并保持唯一匹配/审批/预算，不绕过当前“不支持即fail-closed”。
