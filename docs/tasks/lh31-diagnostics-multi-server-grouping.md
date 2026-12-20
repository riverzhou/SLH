# LH-31 编程助手长程任务卡：单调用多 server 诊断分组

> 状态：**已完成（2026-12-20）**。承接 LH-29/LH-30；用户授权长程目标自动排期。
> 本卡为 `code_diagnostics` 增加 opt-in `all_languages`：一次调用扫描/分组多个
> 已配置的非 Dart LSP server，每组复用单会话批量诊断并共享总预算。

## 1. 目标

1. **opt-in 分组**：新增 boolean `all_languages`（默认 false，旧行为完全不变）。
   true 时：
   - 显式文件可跨多个非 Dart server（无 flag 时旧混合 error 保留）；显式 `.dart`
     文件在 all_languages 下明确 error；Dart 文件不在分组范围。
   - 目录/no paths 用 `_walk` 对支持扩展的源文件按可信注册表分组（忽略不支持
     扩展/内建 Dart，Dart 计数用于空结果提示）；每组需 server 可用，缺 server
     fail-closed；总文件 ≤20（跨组共享），0 匹配/超限明确 error。
2. **组内/组间预算**：每组调用 LH-30 的 `_codeDiagnosticsLsp`（单会话批量，
   initialize 一次/逐文件 didOpen）；组按 displayName/id 排序，文件按相对路径。
   总 timeout 用 Stopwatch 逐组扣减；max_items 按剩余组公平分配并跟踪实际 shown；
   20k 输出按剩余组动态分配；预算耗尽时给跳过的组名/Truncated，不静默丢弃。
   最终 `Summary: X shown across Y of Z server group(s)`。
3. **输出/回滚**：新增组合 header/groups/组 section/final Summary；单 server
   `_codeDiagnosticsLsp` 增加可选 maxOutputChars/onCounts 内部参数（默认原值），
   原 header/footer/过滤不变。错误组返回其原 fail-closed 结果。
4. **证据/收尾**：fake 两 server（Alpha/Beta）显式混合文件分组、独立 session 各1、
   各 didOpen、max_items=2 每组件 1 个 warning + 总 Summary；真实 Go+Python
   无 paths all_languages 分组两错误；无 flag 混合仍 error；全量门禁 + 文档/任务卡。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-31.1 | all_languages schema/分组扫描 | flag 默认 false 旧行为不变；true 时显式混合/目录/no paths 按非 Dart server 分组；Dart 排除、总20上限、缺server fail | **已完成** |
| LH-31.2 | 共享预算与输出 | 逐组剩余 timeout；max_items 公平分配并准确计数；字符预算/Truncated/最终 Summary；组错误 fail-closed | **已完成** |
| LH-31.3 | 证据 | fake 2 server + 预算测试；真实 Go+Python 分组；旧测试全部保持（+2 测试） | **已完成** |
| LH-31.4 | 收尾 | 任务卡/quality/README/AGENTS/roadmap/architecture/ADR、全量门禁、本地 commit、干净树 | **已完成** |

## 3. 明确不做

- 不把 Dart analyzer 与 LSP 混在同一个分组调用；Dart 仍走默认 analyzer/旧路径，
  且 default 行为不改（all_languages 需显式 opt-in，避免启发式成本/兼容风险）。
- 不做并行多 server、跨调用常驻连接/缓存、自动安装 server、单组超过 20 文件；
  不把最大文件数/最大输出增大。
- 不改变其它工具/schema/输出；不新增依赖/工具/prompt 资产；只在
  `code_diagnostics` description/path schema 加 all_languages 说明（R1 记录）。

## 4. 成本/风险/回滚

- R1：`code_diagnostics` description 988→1188 字符（+200）并新增可选 boolean
  schema；收益是 polyglot 工作区模型可一次取多语言诊断。无新依赖/工具/常驻
  prompt/资产；回滚 revert feature commit。
- 风险：多 server 组失败会中止余组（fail-closed）；公平分配可能让首个强错误
  组只显示部分，用户可提高 max_items/指定路径；预算截断会明确提示。仅可信
  注册表/环境，不读工作区命令/设置。
- 只读扫描不执行项目代码/不写文件/不改 hash；server 实例仍按组清理，保留
  LH-26 taskkill 树与 LH-30 会话回收。

## 5. 交付结果

- **已落地**：`all_languages` 可选 boolean（默认 false 旧行为不变）；true 时
  显式混合 non-Dart server 文件/目录/no paths 按 `_languageServers.serverForFile`
  分组（未知扩展忽略、内建 Dart 排除、显式 `.dart` error、缺 server fail-closed），
  跨组总文件≤20、零匹配/超限 error；`_codeDiagnosticsAllLanguages` 排序组/文件，
  逐组复用 LH-30 单会话批量诊断；共享 timeout（Stopwatch 扣减）、max_items
  公平分配（ceil 余量/剩余组，onCounts 精确统计被裁剪文本仍准确）、20k 输出
  动态分配；预算不足输出 Truncated/未扫描组名并给 total Summary；组错误原样
  fail-closed。
- **成本/R1**：description 988→1188 字符（+200）并新增 optional
  `all_languages` boolean schema；无新工具/依赖/常驻 prompt 资产。回滚 revert
  feature commit。
- **证据**：fake Alpha/Beta 两 server：无 flag 混合仍报单 server error；
  all_languages 输出两组件、各1 session/1 didOpen、两 FAKE_ERROR；`max_items:2`
  公平每组件1 WARNING 并最终 `Summary: 2 shown across 2 of 2 server group(s)
  (max_items 2).`，第二轮 sessions 各2（无串组）。真实 Go+Python 根
  all_languages 无 paths：Go/Python 两组件、UndeclaredName/reportArgumentType
  双错误、最终 `Summary: 2 shown across 2 of 2 server group(s) (max_items 50).`；
  无 flag 同一对文件仍 mixed server error。新增2测试 → **223 测试**
  （domain38/contracts2/adapters139/UI26/app18）。
- **全量门禁**：223 测试通过、格式117文件0待改、架构61文件0违规、
  `flutter analyze`无问题、`flutter build windows` Release 成功；无模型调用
  （0 tokens）、无新 pub 依赖/许可变化。
- **未验证/限制**：all_languages 仅非 Dart LSP 分组（Dart analyzer 不混跑）；
  匹配 server 缺失会失败；仍单调用≤20文件/无跨调用缓存/并行/自动安装；首组
  强错误可能用满其公平份额，可提高 max_items 或指定路径；真实多组只 Go+Python/
  fake 两 server，未测其他两两组合/平台。
- **本地提交（未 push/tag）**：`9ae7f36` — `feat: group diagnostics across trusted
  language servers`；本卡收尾文档另见随后 `docs: close LH-31 ...` 提交。
