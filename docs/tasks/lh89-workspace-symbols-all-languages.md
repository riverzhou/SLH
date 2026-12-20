# LH-89 编程助手长程任务卡：code_workspace_symbols opt-in all_languages

> 状态：**已完成（2026-12-21）**。本轮沿用编程助手长程目标授权；为只读工作区
> 符号搜索增加 opt-in 多 server 分组查询，仍不写文件、不执行项目代码、不新增依赖。

## 1. 目标

`code_workspace_symbols` 原一次调用只选一个语言 server（显式 path、manifest
自动选择或 Dart）。多语言仓库需要单调用跨 server 查询符号。新增 opt-in
`all_languages:true`（默认 false，旧行为完全不变）：

1. `all_languages:true` 时不允许同时给 `path`；先 `_throwIfLanguageServerConfigInvalid`，
   扫描 workspace 现有源文件（`_walk`），对每个有匹配文件的可信 server 选择一个
   seed（按 `server.id` 去重，保留首次遇到的相对路径），按 server `displayName`
   （相同再按 id）排序分组。无匹配源文件/配置非法 fail-closed。
2. 对每个分组复用既有单-server `code_workspace_symbols` 逻辑（显式 seed path +
   原 LSP barrier/workspace/symbol/符号解析/路径哈希/能力门）。分组顺序执行，
   共享总 `max_items`、总 `timeout_ms` 与总输出 ≤12000 字符；每次调用仅使用剩余
   预算；剩余超时 <1000ms 或输出预算不足明确失败/截断，不并发启动多 server。
3. 输出多语言 header：query、分组数/每组一个 session、groups 列表（displayName
   + seed relative path）；每组打印 `--- <displayName> (seed <relative>) ---`
   及既有单组结果；末尾 Summary 为总 shown / 已运行组数 / 总组数。
4. 组内 item budget 用剩余 maxItems；若达到总 item budget 且仍有剩余结果/组，
   输出明确 `Truncated`；输出预算不足则明确截断剩余组，总输出仍≤12000。
5. 单 server 模式（无 all_languages）行为/输出/预算不变；新增双 fake server
   测试覆盖分组/排序/seed/共享 max_items/非法参数；全量门禁/文档/commit。

## 2. 明确不做

- 不新增工具、依赖、prompt 资产或写操作；不修改单 server LSP 解析/路由/
  自动 manifest 选择、Dart 默认或 `SLH_LSP_SERVERS` 配置格式。
- 不并发查询 server、不跨调用保持 LSP 进程、不合并/重命名/应用符号、不访问
  返回符号的 URI 源文件（除既有 workspace 内版本哈希）；
- 不实现跨 server 去重（不同 server/语言的符号分别按组展示）、LSP workspace
  符号过滤/排序参数、分页、自定义 query 语言范围或新 schema 参数（除
  `all_languages` bool）。
- 不把 `all_languages` 当全文搜索；仍要求 LSP `workspaceSymbolProvider`，
  Dart 也作为普通 server 组参与（不排除 Dart）。

## 3. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-89.1 | 工具 schema/all_languages 分派 | `all_languages` bool 校验；path 互斥；默认 false 旧路径不变 | **已完成** |
| LH-89.2 | 多 server 扫描/分组/预算 | 每 server 首个 seed、排序、顺序查询、共享 max_items/timeout/output、组间截断、summary | **已完成** |
| LH-89.3 | 双 fake server 测试/门禁/文档 | 2 groups 各 FakeThing、groups/seed/path/Summary 正确；max_items=1 仅第一组且截断；path 互斥/非 bool 拒绝；301 测试/build/docs/commit | **已完成** |

## 4. 成本、风险与回滚

- R1：`code_workspace_symbols` description 824→1019 ASCII 字符（+195，约49 token
  本地粗估、非 provider tokenizer），新增一个 bool schema 属性；无新工具/依赖/
  prompt。收益：多语言 workspace 在一个调用中跨可信 server 搜索符号，跨组共享
  预算，不必由模型逐个猜 manifest/path 调多次。
- 预算/安全：all_languages 仅扫描 workspace 源文件、只读；默认 false 不改变现有
  单 server/schema 成本；总 max_items/timeout/output 与单组一致；无新写文件/
  命令执行/网络；每组仍是受信 LSP server；错误/超时/截断有界、顺序退出。
- 风险：`_walk('.')` + 每 server 一个 seed 与单 server 自动选择类似，首个 seed
  不保证覆盖所有包/索引；由 server workspace/symbol 能力决定，不保证每个项目
  完整；all_languages 若遇到有匹配扩展但不可用的 server 会按 fail-closed 报错。
- 回滚：关闭/移除 all_languages 分支与 schema 属性即可恢复单 server 行为；共享
  辅助仅 `_max_output_chars` 内部参数和可选 clipping 变量，默认仍是 12000。

## 5. 交付结果

- `workspace_read_only_tools.dart`：
  - `code_workspace_symbols` schema 增加 `all_languages` bool；description 更新；
  - 入口校验 bool、`true` 时 path 必须为空并调用
    `_codeWorkspaceSymbolsAllLanguages`；新增可选内部 `_max_output_chars` 供分组
    预算（非 schema，模型不可见；默认12000，范围400..12000）；
  - 新 `_codeWorkspaceSymbolsAllLanguages`：校验 server 配置、`_walk('.')` 按
    `_languageServers.serverForFile`/`_languageServerForFile` 找 seed 并去重、
    按 displayName/id 排序；输出多语言 header；逐组用剩余 timeout/maxItems/
    输出预算递归调用单 server `code_workspace_symbols`（显式 seed path），解析
    `results: N shown of M returned` 累计；item budget 达到或输出预算不足时
    Truncated 并停止后续组；末尾 Summary；总输出 clip 12000。
  - 修复期间发现的误插入：确保 all_languages 只在 code_workspace_symbols 入口，
    code_completion 行为未改变（旧测试通过）。
- `multi_language_lsp_test.dart` 新增 1 个测试：两个可信 fake server
  （FakeA `.fake` + `a.fake`，FakeB `.other` + `b.other`，同一 fake_lsp.dart）；
  `all_languages:true` 输出多语言 header、`all_languages: 2 server group(s), one
  session per group`、`groups: FakeA (a.fake), FakeB (b.other)`、两组 header/
  workspace search/path=a.fake|b.other、`Summary: 2 shown across 2 of 2 server
  group(s) (max_items 20).`；`max_items:1` 只运行 FakeA、含 Truncated 与
  `Summary: 1 shown across 1 of 2 server group(s) (max_items 1).`；带 path 与
  非 bool 参数明确失败。
- 全量门禁：**301 测试通过**（domain43/contracts2/adapters204/UI29/app23）、
  格式135、架构71、`flutter analyze` 无问题、Windows Release 成功；无新依赖。
- 文档：README/AGENTS/roadmap/architecture/quality §4.115。
- 本地提交（未 push/tag）：`<LH89_FEAT_HASH>` —
  `feat: search workspace symbols across languages`；随后
  `docs: close LH-89 workspace symbols batch`。

## 6. 未验证与后续

- 双 fake server 验证分组/预算/错误面，不是所有真实语言 server；未在真实
  Dart+Go/Rust 多语言仓库上对比 all_languages 符号完整性；未验证每个真实
  server 的 workspace/symbol 对单 seed 是否覆盖全部 package。
- 不实现并发/跨组去重/分页/函数级查询；不保证 all_languages 包含真实
  workspaceSymbolProvider 缺失的 server（缺失 capability 由单组 fail-closed
  返回错误）。
