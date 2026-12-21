# LH-120 编程助手长程任务卡：浏览器观察截断不拆分 UTF-16 surrogate pair

> 状态：**已完成（2026-12-21）**。发现观察工具文本截断直接 `substring` 按 UTF-16
> code unit 切，可能把 emoji/补充平面字符的代理对拆开，输出孤立 surrogate；
> 统一 `_clipObservationText` 防拆分，并修复 browser_snapshot 的直接 substring。

## 1. 问题与修复

- 原 `_clipObservationText(text,maxChars) => text.substring(0,maxChars)`；
  `_clipObservationWithNotice` 的 head 也直接 substring；browser_snapshot 更有
  独立的 `cleaned.substring(0,maxChars)`。当截断边界落在一个 emoji 的 high
  surrogate 上时会保留未配对 surrogate，工具结果可能无法严格 UTF-8 编码/显示
  异常；对 AX/输出所有截断路径均有风险。
- 生产修复（`observation_tools.dart`，R1+0/无 schema/依赖变化）：
  - `_clipObservationText`：长度不足直接返回；maxChars<=0 返回空字符串；否则
    查看位置 maxChars-1 的 code unit，若为 high surrogate (D800..DBFF) 将 end
    减1后再 substring；这样不会拆开代理对（相当于少保留1个 code unit）。
  - `_clipObservationWithNotice` 的 head 改用 `_clipObservationText(text,keep)`；
  - `browser_snapshot` 的 DOM max_chars 截断改用 `_clipObservationText(cleaned,maxChars)`。
  - 不改变 maxChars 预算上限/notice/输出字段/观察行为/日志；无新 helper 对外 API。

## 2. 测试与真实证据

- `observation_tools_test.dart` 新 helper `_hasUnpairedSurrogate`（遍历 high/low
  surrogate 配对是否合法）与新真实测试
  `browser observation clipping does not split UTF-16 surrogate pairs`：
  - 本机 Chrome/Edge 可用时启动本地 HTTP 页：
    `<p>` 内 2000 个 `😀`（每字符2 code units），总 DOM 输出约4114 chars；
  - 对 max_chars=1000,1001,1002,1003 各调用真实 browser_snapshot；
  - 断言非错误、包含 `truncated at`、输出无任何孤立 surrogate。
  - 先只修公共 helper 时该测试 max_chars=1001 仍失败（发现 snapshot 直接
    substring 路径）；改为 `_clipObservationText` 后4个边界全部通过。
- 无新依赖/权限/存储；测试无外部网络。
- 全量 compact adapters 在 LH-120 首次运行时出现既有真实 UIA set_value 测试
  偶发失败：200ms 后读取 UIA 树得到 `Edit=eUIA hello`（应 `Edit=UIA hello`），
  6次单独重跑均通过。将该测试固定 `Future.delayed(200ms)` 改为最多100次×50ms
  轮询 `readWin32UiaTree` 直到期望值（仍断言最终包含 `Edit=UIA hello`），避免
  高并发全量运行时 UIA 文本更新尚未稳定造成假失败；不修改生产 SetValue 实现。

## 3. 成本/风险/回滚

- R1+0；每次截断多一次 codeUnitAt/分支，线性 substring 不变；无额外内存/IO。
- 行为：截断长度在高 surrogate 边界时可能比 maxChars 少1 UTF-16 unit，文本更
  正确；其余不变。回滚：恢复旧 helper/notice/snapshot substring 与新测试。

## 4. 交付结果/验证

- 生产：`observation_tools.dart` surrogate-safe `_clipObservationText` + notice
  head + snapshot max_chars 使用。
- 测试：新真实 emoji boundary 测试；原 URL 边界/offscreen/desktop/ screenshot
  测试保持；desktop 真实 set_value 的读取改为有界轮询（见上）。
- 全量：**340 测试**通过（domain47/contracts2/adapters230/UI36/app25）、
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功；无新依赖。
- 文档：README/AGENTS/roadmap/architecture/quality §4.147。
- 本地提交（未 push/tag）：`<LH120_FEAT_HASH>` —
  `fix: avoid splitting surrogate pairs in browser observation clipping`；随后
  `docs: close LH-120 surrogate-safe clipping batch`。

## 5. 未验证与后续

- 仅 observation_tools 的截断 helper/browser_snapshot；其他模块中可能存在的
  直接 substring 截断未全仓审计；未做真实模型 provider 编码端到端/其他平台；
  完整 CUA/工程深化待续。
