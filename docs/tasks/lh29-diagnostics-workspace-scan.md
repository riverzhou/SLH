# LH-29 编程助手长程任务卡：非 Dart 诊断的目录/工作区扫描

> 状态：**已完成（2026-12-20）**。承接 LH-22–LH-28；用户授权长程目标自动排期
> 执行。本卡让 `code_diagnostics` 在非 Dart 项目中也能按目录/工作区批量取证，
> 但保留单 server/单调用、有界与 fail-closed，不一次调用混跑多语言 server。

## 1. 目标

1. **目录与工作区范围**：`code_diagnostics` 对非 Dart 支持显式目录、显式文件
   +目录、以及（省略 paths 时）按根 manifest 自动选定的非 Dart 工作区；扫描
   `_walk` 有界结果里匹配所选 server 扩展名的源文件。行号/显示仍相对 workspace。
2. **server 选择规则**：显式非 Dart 文件优先决定 server；多个显式文件若属于不同
   server 仍 error；Dart 与非 Dart 显式文件混合仍 error。若只有目录或无 paths，
   用 LH-28 的固定 manifest 优先级（Dart→pubspec、Go、Rust、Python、TS、C/C++）；
   命中非 Dart manifest 但 server 不可用 fail-closed；无任何 manifest 时保留旧
   Dart analyzer 默认；Dart 文件/paths/目录在 Dart 项目中的旧行为保持。
3. **有界扫描**：递归扫描沿用 `_walk`（≤5000文件/30000扫描、忽略 build/.git 等、
   不跟随 symlink）；按扩展名过滤、按 canonical 路径去重、按相对路径排序；
   **每次调用最多 20 个非 Dart 文件**，超过直接 error 提示 narrow/fewer，不静默
   截断；0 个匹配文件明确 error。总 timeout/MinSeverity/maxItems/输出≤20000 沿用。
4. **证据/收尾**：真实 Go（目录/无paths 自动）、C/C++（CMake 根扫描）、Python
   （pyproject `.` 目录）、TypeScript（无 paths tsconfig）、Rust（`src` 目录）诊断
   回归；空目录/超20文件错误；Dart 原回归保持；全量门禁与文档/任务卡/ADR。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-29.1 | 目录/工作区扫描逻辑 | 显式非 Dart 文件优先 server；无path/目录用 manifest；Dart混合/多server仍 error；_walk 过滤/去重/排序 | **已完成** |
| LH-29.2 | 有界与错误 | 20 文件上限 error；0 匹配 error；缺 server fail-closed；不改写/不执行项目代码 | **已完成** |
| LH-29.3 | 真实回归 | Go/C/C++/Python/TS/Rust 自动/目录诊断；Dart 旧测试保持；空目录/超限/缺 gopls 证据 | **已完成** |
| LH-29.4 | 收尾 | 任务卡/quality/README/AGENTS/roadmap/architecture/ADR、全量门禁、本地 commit、干净树 | **已完成** |

## 3. 明确不做

- **不**在一次调用中把不同 server 的文件分组并串行/并行分析；需要多语言时按
  语言拆调用（可显式文件+目录选择 server）。Dart 与非 Dart 混合显式文件继续报错。
- 不做全部语言自动枚举/每个 manifest 多语言都扫；无任何 manifest 的非 Dart
  目录仍需显式文件选择 server。不实现全仓无限扫描、并行/常驻 server、后台索引。
- 不改变 `code_workspace_symbols`/写入/只读边界，不增加依赖/工具/prompt 资产。

## 4. 成本/安全/回滚

- R1：只改 `code_diagnostics` description 709→988 字符（+279）；无新工具/常驻
  prompt/资产。路径仍 canonical/symlink containment；扫描只读文件系统，不执行
  项目代码；每文件仍复用 LSP 硬 timeout/kill/清理；最多20文件限制避免失控。
- 不写文件/不改 `_observedHashes`；输出 hash 来自发送给 LSP 的快照字节。
- 回滚：revert feature commit；Dart 与显式非 Dart 文件路径兼容保持。

## 5. 交付结果

- **已落地**：`_detectManifestServer` 从 workspace symbols 复用给 diagnostics；
  `code_diagnostics` 非 Dart 现支持显式目录、显式文件+目录、以及 no paths 时
  按固定 manifest 优先级（go.mod/Cargo.toml/Python/tsconfig/C/C++；
  pubspec/无 manifest 时 Dart analyzer 旧路径）自动选 server 并扫描。显式非 Dart
  文件优先决定 server；不同 server 显式文件或 Dart+非Dart 显式文件混合仍 error。
  `_walk` 扩展过滤/canonical 去重/相对路径排序；最多20个非 Dart 文件/调用，
  超限/零匹配明确 error，不静默截断。Dart analyzer 路径/输出保持。
- **风险/成本**：description 709→988 字符（+279）；无新工具/依赖/prompt 资产；
  只读扫描、不执行项目代码；保留所有原 timeout/kill/清理/输出边界。回滚 revert
  feature commit。真实 evidence：Go broken 目录/根 no paths、C/C++ CMake 根、
  Python pyright `.`、TypeScript tsconfig no paths、Rust `src` 目录均成功；
  `empty` 0 匹配与 21 个 Go 文件超限均拒绝（未启动 server）；Dart 旧测试通过。
  未新增测试函数（仍 220）。
- **全量门禁**：220 测试通过（domain 38、contracts 2、adapters 136、UI 26、
  app 18）、格式 117 文件 0 待改、架构 61 文件 0 违规、`flutter analyze` 无问题、
  `flutter build windows` Release 成功；无模型调用（0 tokens）、无新 pub 依赖/
  许可变化。
- **未验证/限制**：单 server/调用（混合多语言需拆调用）；无 manifest 的非 Dart
  目录仍需传一个该语言显式文件选择 server；不解析 .gitignore 文件（只用内建
  ignoredDirectories）；超过 20 文件直接失败不自动分批；大目录可能触及 timeout；
  其它平台/未装 server 未验证。
- **本地提交（未 push/tag）**：`b8d0de2` — `feat: scan directories for non-Dart
  diagnostics`；本卡收尾文档另见随后 `docs: close LH-29 ...` 提交。
