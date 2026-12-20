# LH-30 编程助手长程任务卡：单 server 会话批量诊断

> 状态：**已完成（2026-12-20）**。承接 LH-24/LH-29；用户授权长程目标自动排期。
> 本卡把非 Dart 多文件诊断从“每文件新起一次 LSP server”提升为“一次会话逐文件
> didOpen + 收首个 publishDiagnostics”，解决逐文件启动成本并使 20 文件上限更可用。

## 1. 目标

1. **连接生命周期拆分**：LSP client 抽出 `_withLanguageServerConnection`（启动、
   error/timeout/finally 清理集中）与 `initializeSession` / `openDocument`；
   `initializeDocument` 保留原语义（initialize→initialized→didOpen）；所有旧工具
   走同一路径，行为/错误文案保持。
2. **批量诊断 API**：新增 `LspFileDiagnostics` 与 `readDiagnosticsBatch`：一次
   process/connection 内 initialize 一次，逐文件发送 didOpen、等待该 URI 的首个
   publishDiagnostics；Rust 首文件 didOpen 后只 quiescent 等待一次；Dart 逐文件
   等 analyzerStatus idle；结果与输入顺序一致。`readDiagnostics` 变单文件 wrapper。
3. **工具接线**：`_codeDiagnosticsLsp` 先按原规则读取 UTF-8/hash、扣减剩余总
   timeout，然后一次 `readDiagnosticsBatch` 分析全部文件；按总 min_severity/
   max_items/timeout/输出≤20000 过滤；错误路径/超时/取消/清理仍 fail-closed。
   输出 footer 标明 `N file(s) over one server session; first publish after didOpen`。
4. **证据/收尾**：真实 Go（root 2文件）、C/C++（root 3文件）、Rust（src 2文件）
   多文件回归；fake LSP 新测试证明 2 文件只发生 1 次 initialize、2 次 didOpen、
   alternate URI/publish capability 仍匹配；原单文件/超时/工具回归保持；全量门禁。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-30.1 | connection/session 重构 | `_withLanguageServerConnection` + initializeSession/openDocument；旧 document connection 行为不变 | **已完成** |
| LH-30.2 | readDiagnosticsBatch + 工具接线 | 一会话多文件、结果顺序/hash 对应、总 timeout 扣减、错误/超时保持 | **已完成** |
| LH-30.3 | 证据 | 真实 Go/C/Rust 多文件通过；fake session log=1、didOpen=2、双文件诊断；原测试保持（+1 测试） | **已完成** |
| LH-30.4 | 收尾 | 任务卡/quality/README/AGENTS/roadmap/architecture/ADR、全量门禁、本地 commit、干净树 | **已完成** |

## 3. 明确不做

- 不把多 server 分组到同一 `code_diagnostics` 调用；不改 20 文件上限；不增大
  输出/工具 timeout 上限；不加入常驻 server/跨调用缓存/并行多连接。
- 不改变其它 LSP 工具语义（documentSymbol/definition/references/hover/
  completion/codeAction/format/rename/workspace symbols），只是共享抽出的会话
  生命周期 helper；不新增依赖/工具/prompt 资产/模型可见 description 变化（R1 0）。
- 不把 Dart `code_diagnostics` 从 analyzer CLI 改走 LSP（只保证 readDiagnostics
  Dart 路径若被调用保持 idle 语义）。

## 4. 成本/风险/回滚

- 只改 adapters LSP client 与 `_codeDiagnosticsLsp` 接线；无新依赖/网络/权限。
  R1 +0（工具 description/schema 不变；footer 仅工具输出文本）。
- 风险：多文件共享连接时 server 不按 didOpen 逐 URI 推诊断/迟发/错误范围；真实
  Go/C/Rust + fake 证据覆盖；单文件 wrapper 回归全部原工具。超时仍整棵树 taskkill。
- 回滚：revert feature commit；原 `readDiagnostics`/单文件连接路径可恢复。

## 5. 交付结果

- **已落地**：抽出 `_withLanguageServerConnection` 集中进程启动/异常映射/finally
  stdin close/taskkill 树/退出等待/dispose；`initializeDocument` 拆为
  `initializeSession` + `openDocument` 并保留 wrapper；新增
  `LspFileDiagnostics`/`readDiagnosticsBatch`；`readDiagnostics` 变单文件 wrapper。
  `_codeDiagnosticsLsp` 预读 UTF-8/hash 并扣减总 timeout，单次 batch initialize
  一次、逐文件 didOpen 等首个 publishDiagnostics（Rust 首文件 quiescent 一次，
  Dart idle 逐文件），结果顺序与 files 一致；footer 标明
  `N file(s) over one server session; first publish after didOpen`。
- **成本/R1**：tool description/schema 未改，仅 footer 输出文字变化 → 模型可见
  输入 +0；无新工具/依赖/prompt 资产。回滚 revert feature commit。hash 仍来自
  发送给 server 的同一读取字节；总 timeout/20 文件/min_severity/max_items/20000
  输出承接。
- **真实证据**：Go root 2 文件、C/C++ root 3 文件、Rust `src` 2 文件（新增
  src/util.rs）多文件批诊断全部通过；原有写/格式/rename/单文件诊断/workspace
  symbols 回归通过；fake 新测试
  `diagnostics batch reuses one server session for multiple files` 断言两文件
  `sessions.log` 仅一行 initialize、wire.log 两行 didOpen 均 batch-lang、双文件
  FAKE_ERROR（alternate URI 匹配 + require publish capability）以及 footer/
  error 输出。新增 1 测试 → **221 测试**（domain38/contracts2/adapters137/UI26/
  app18）。
- **全量门禁**：221 测试通过、格式117文件 0 待改、架构61文件 0 违规、
  `flutter analyze` 无问题、`flutter build windows` Release 成功；无模型调用
  （0 tokens）、无新 pub 依赖/许可变化。
- **未验证/限制**：单 server/调用、≤20 文件上限（不自动分批/跨调用常驻缓存）；
  每文件仍 didOpen；若某文件不发布诊断整批按 timeout 失败；Python/TS 当前真实
  多文件证据仍单文件（Go/C/C++/Rust/fake 多文件覆盖）；不并行/不跨平台实测。
- **本地提交（未 push/tag）**：`8f8ac17` — `perf: batch diagnostics over one
  language server session`；本卡收尾文档另见随后 `docs: close LH-30 ...` 提交。
