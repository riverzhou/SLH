# LH-146 编程助手长程任务卡：desktop_screenshot 最小化/失效 hwnd 拒绝与无 artifact 残留测试

> 状态：**已完成（2026-12-21）**。仅测试/文档（生产/R1/schema/依赖不变）：
> 补齐 LH-144 desktop_screenshot 的失败路径实际证据：最小化窗口明确拒绝、
> 失效 hwnd拒绝，且两者都不在 temp artifact 目录留下新文件。

## 1. 新测试

`desktop_input_tools_test.dart` 新真实 Windows test
`desktop_screenshot refuses minimized or stale hwnd without retaining artifacts`：
- `_startInputProbe(minimized:true)` 启动真实被最小化Win32 probe；
- createObservationTools找desktop_screenshot；记录
  `Directory.systemTemp/slh_desktop_screenshots` 现有路径集合before；
- call hwnd → isError true、文本含 `minimized` 与 `no capture was performed`；
- call stale hwnd2147483000 → isError true、含 `not a current visible top-level
  window`；
- 断言 artifact目录现有路径集合减去before为空（失败不保留新artifact）；
- tearDown停止probe/现有workspace清理；定向passed。
- 新增1 test：adapters247→**248**，总测试361→**362**；format148、架构77不变。

## 2. 成本/风险/回滚

- 仅测试/文档；无生产/依赖/权限/存储变化；不恢复/激活最小化窗口；不创建PNG。
- 回滚删除新test/taskcard/文档恢复LH-145。

## 3. 交付结果/验证

- 新失败边界回归通过：最小化/失效hwnd拒绝且无新增artifact。
- 全量：**362 测试**通过（domain49/contracts2/adapters248/UI38/app25）、
  format148、架构77文件0违规、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.182。
- 本地提交（未 push/tag）：`<LH146_FEAT_HASH>` —
  `test: cover desktop screenshot minimized and stale refusals`；随后
  `docs: close LH-146 desktop screenshot refusal test batch`。

## 4. 未验证与后续

- 仅自建Win32 probe失败路径；未验证capture API本身异常/真实第三方/硬件加速/
  受保护窗口/高DPI/其它平台/真实模型A/B；Windows-first CUA/工程深化待续。
