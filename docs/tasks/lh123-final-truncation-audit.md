# LH-123 编程助手长程任务卡：截断审计收尾（Windows 标题/质量报告 answer）

> 状态：**已完成（2026-12-21）**。LH-120~122 后复查全仓直接 `substring(0,…)`：
> 剩余面向内容的截断仅 `win32_desktop.dart` `_windowTitle` 300 chars 与
> `bin/slh_quality.dart` answer 4000；修复为代理对安全。其余确认是安全 helper
> 内部/ASCII hash-hex/tab/edit offset 边界。

## 1. 修复（R1+0/无 schema/prompt/依赖变化）

1. `win32_desktop.dart` `_windowTitle`：
   - 原 `title.replaceAll...trim(); oneLine.length<=300 ? oneLine : oneLine.substring(0,300)`；
   - 改为：>300 时 `end=300`；若 `oneLine.codeUnitAt(end-1)` 是 high surrogate
     (D800..DBFF) `end--`，再 substring；不拆 emoji；
   - 不改 GetWindowText 容量1024/单行化/300上限/其他窗口字段。
2. `apps/slh_app/bin/slh_quality.dart`：
   - 新增文件内 `_clipUtf16Head`（同模式）；`record['answer'] = _clipUtf16Head(text,4000)`；
   - 质量评估脚本仅写报告摘要；不改评分/请求/输出目录/key处理。
3. 审计剩余 grep 命中：observation/workspace/LSP/test-parser/truncator 的
   `substring` 在安全 helper 内或 newline 前；workspace 2530 是 UTF-16 edit offset
   应用（非显示截断）；hash `.toString().substring(0,24)` 与 tab 定位 `substring(0,tab)`
   是 ASCII 固定边界；test parser `line.length-3` 剥 ASCII 后缀。未改这些语义。

## 2. 真实测试

- desktop_input_tools_test.dart 新 `_hasUnpairedSurrogate` 与测试
  `desktop window title truncation keeps UTF-16 surrogate pairs intact`：
  真实 Win32 探针 SetWindowTextW 标题 `'A' + '😀'*250`（UTF-16 length501）；
  `win32.listWin32Windows()` 该 hwnd.title：
  length<=300、无孤立 surrogate、startsWith('A😀')、endsWith('😀')、runes.length=150
  （A+149个emoji；旧 substring(0,300) 会包含 index299 的 high surrogate）。
  定向测试 passed。
- slh_quality.dart answer 截断脚本 helper 由代码审计覆盖；没有独立脚本单测，
  本轮未实际运行质量 A/B（不声明真实模型质量收益）。

## 3. 成本/风险/回滚

- R1+0；一次 codeUnitAt/分支；标题可能比300少1 UTF-16 unit，正常 BMP 不变。
- 回滚：恢复两处 substring 与移除新标题测试；无依赖/迁移。

## 4. 交付结果/验证

- 生产：win32_desktop 窗口标题/quality report answer surrogate-safe head。
- 测试：新真实 emoji 标题测试；原长标题审批/离线/最小化/UIA 测试保持。
- 全量：**343 测试**通过（domain47/contracts2/adapters233/UI36/app25）、
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功；无新依赖。
- 文档：README/AGENTS/roadmap/architecture/quality §4.150。
- 本地提交（未 push/tag）：`<LH123_FEAT_HASH>` —
  `fix: complete surrogate-safe truncation audit`；随后
  `docs: close LH-123 truncation audit batch`。

## 5. 未验证与后续

- `slh_quality` answer helper 无独立单测/未运行真实评估；其他非截断语义
  substring 不再改动；未做真实 provider UTF-8 端到端/其他平台/真实模型 A/B；
  完整 CUA/工程深化待续。
