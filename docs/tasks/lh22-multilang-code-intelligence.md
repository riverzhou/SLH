# LH-22 编程助手长程任务卡：多语言 LSP 只读导航

> 状态：**已完成（2026-12-20）**。本卡承接已完成的 LH-1…LH-21，不改变
> [roadmap.md](../roadmap.md) 的 Stage C 顺序。用户本轮再次明确：以完善、完备、
> 强大的编程助手为阶段性目标，自行排期并持续推进，不以“说一句动一下”的方式等待
> 逐步确认。本卡只覆盖其中当前可安全交付的窄切片，范围外的能力保持诚实未实现。

## 1. 为什么先做这一步

现有真实代码智能只支持 `.dart`（`code_diagnostics` 依赖 Dart 专用 analyzer，
其余 tools 走 Dart language server）。用户的目标是最终覆盖所有编程语言；不能靠
复制 Dart 分支或声称“任意文件都能分析”来制造覆盖假象。最小而承重的下一步是：

- 把 LSP JSON-RPC/进程生命周期/超时清理从 Dart 专用参数中抽离；
- 以用户信任的环境（不是模型可写的工作区文件）配置任意 LSP server；
- 先让 **只读** 的 `code_symbols`、`code_definition`、`code_references`、
  `code_hover` 按文件扩展名选择真实 server；
- 以本机真实 `dart`、`gopls`、`clangd` 与一个真实子进程 fake LSP server 验证，
  不把未安装/未运行的 server 写成已验证。

## 2. 可验收目标（LH-22）

1. **通用注册表/传输层**：`LanguageServerSpec` 描述 id/显示名/命令/参数/扩展名/
   languageId/初始化选项；Dart 保留 `$/analyzerStatus` readiness 兼容；其他 server
   不等待 Dart 私有通知；每请求 timeout、kill、退出清理、stderr 有界保持。
2. **预置发现**：Dart、Go（gopls）、C/C++（clangd）、Rust（rust-analyzer）、
   Python（pyright-langserver）、TypeScript/JavaScript（typescript-language-server）
   的保守命令与 languageId 映射；找不到可执行文件时明确报错与安装提示。
3. **可信任意语言配置**：环境变量 `SLH_LSP_SERVERS`（JSON）可定义额外 server；
   不接受工作区文件提供的命令/参数；校验有限长度、id、扩展名、languageId、参数；
   配置错误 fail-closed，不静默忽略。内置 command 可用 `SLH_*_PATH` 覆盖。
4. **四个工具多语言化**：输入仍是现有 schema；`.dart` 输出保持兼容；其他受支持
   扩展用对应 server，输出 server 标签、真实 LSP 结果、查询时 SHA-256、既有
   max_items/长度裁剪；无 server/不支持能力时清晰 error；不写文件、不改
   `_observedHashes`、不创建 `.dart_tool`。
5. **验证**：Dart 全量回归；真实 gopls（Go）与 clangd（C/C++）的 symbols/hover/
   definition/references；自定义 fake LSP 配置路径与拒绝用例；全量 format/analyze/
   architecture/tests/Windows build 与文档同改；本地 commit，不 push/tag。

## 3. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-22.1 | 通用 LSP 契约、注册表与传输层 | 真实 Dart 行为兼容；stdio JSON-RPC、初始化选项、能力检查、超时 kill、有界 stderr | **已完成** |
| LH-22.2 | 多语言只读导航四工具 | Dart/Go/C/C++ 真实结果；readonly 不暴露；边界/能力/缺 server 错误 | **已完成** |
| LH-22.3 | `SLH_LSP_SERVERS` 任意语言配置 | 合法自定义 server 真实调用；坏 JSON/重复扩展/越界/坏参数 fail-closed；仅信任环境 | **已完成** |
| LH-22.4 | 收尾与证据 | quality/README/AGENTS/roadmap/task card、全量门禁、提交、工作树干净 | **已完成** |

## 4. 安全、成本与不做

- 不新增依赖/provider/存储/协议政策；复用纯 Dart stdio 与现有工具集。
- `SLH_LSP_SERVERS` 由启动进程的用户环境提供，等价于用户选择本地开发工具；工作区
  内任何文件都不能提供 command/args。无 shell 拼接、参数数组直传、无网络新增、
  继承现有环境，不持久化、不记录 server 环境值。模型只能选择受支持扩展的路径，
  不能传 command/args/env。
- 默认只读、无需 read-before-edit；这些观测不授予编辑权限。每个请求有硬
  timeout，finally 关闭 stdin、kill、等待退出（2s），不留下常驻 server/索引。
- 仅四个只读工具本批多语言化；`code_completion`、`code_rename_*`、`code_format`、
  `code_actions`、`code_diagnostics`、`code_workspace_symbols` 仍按既有 Dart 语义
  工作（未改工具描述以免虚假扩大）。非 Dart 写操作、常驻 LSP、后台索引、UI
  设置、C4 键鼠输入、新模型/插件均不在本批。
- R1：只改四个工具 description，让模型知道非 Dart 文件何时可用所选 LSP；不新增
  常驻提示或工具数量。记录 description 字节差、回滚（revert 本批 commit）、默认
  关闭外配置的证据。关闭方式：不配置非内置 server、文件扩展名不在注册表即明确
  error；现有 Dart 工具面对旧输入行为不变。
- 遇到需要新依赖、权限/存储变更、缺失真实 server 且无替代验证、连续失败或用户
  决策时记录恢复点并停，不伪造通过。

## 5. 每里程碑固定流程

1. 只做一个子里程碑，先写清输入/错误/超时/权限/成本；
2. 纯 Dart adapter 层实现，真实 server 优先，fake 只补边界；
3. 跑直接测试 → 既有 Dart 回归 → 全量 format/analyze/architecture/tests/build；
4. 更新任务卡/roadmap/quality/README/AGENTS（同次），本地 commit；
5. 自动进入下一个未完成项；本卡完成后更新 goal 并继续下一个经确认的 Stage C 候选。

## 6. 本卡之后（自动继续，不预支承诺）

- **LH-23 多语言 Code Intelligence II**：在 LH-22 通用层上评估并实现
  `code_workspace_symbols`、`code_completion`、`code_actions`、`code_format`、
  `code_rename_preview/apply`、基于 LSP diagnostics 的非 Dart 诊断；每类需能力
  检查、languageId/initialize options、写路径安全与真实 server 证据。
- **LH-24 长任务/自动化深化**：再评估 C4 受控输入、持久化 LSP、跨语言测试证据等；
  其中键鼠输入仍需独立安全 ADR/窗口授权设计，不能因“自动”跳过确认边界。
- 每个后续切片另写任务卡；不以一个巨型提交或一次性“全语言支持”声称代替证据。

## 7. 交付结果

- **本地提交（未 push/tag）**：`2a7b763` — `feat: add multi-language read-only LSP navigation`；
  本卡收尾文档另见随后 `docs: close LH-22 ...` 提交。
- **已落地**：`language_server_client.dart` 共享 JSON-RPC/stdio 传输与
  `language_server_registry.dart` 可信注册表（ADR 0008）；四个只读工具
  `code_symbols` / `code_definition` / `code_references` / `code_hover` 按扩展名使用
  Dart/Go/C/C++/Rust/Python/TypeScript presets 或进程环境 `SLH_LSP_SERVERS` 自定义
  server；其余 LSP 工具仍 Dart-only。无新依赖/新 prompt 资产/常驻 server。
- **安全**：工作区/模型不能提供 command/args/env；严格配置解析与 fail-closed；
  initialize capability 门；每请求 timeout+退出清理；Dart-only analyzerStatus
  readiness 不误用于其他 server。Dart 原行为/输出/readonly 边界保持。
- **真实验证**：Windows 11 + Dart 3.14.0、gopls v0.23.0、clangd 21.1.8；
  `multi_language_lsp_test.dart` +6 测试，真实 Go（symbols/hover/definition/
  references）、真实 C/C++、真实 fake LSP 子进程（环境配置、languageId、
  initialization_options、capability 缺失、坏配置、缺 server）。Dart 旧测试保持，
  仅更新 unsupported-extension 断言到新的明确错误。
- **全量门禁**：214 测试通过（domain 38、contracts 2、adapters 130、UI 26、app 18），
  格式 116 文件 0 待改，架构 61 文件 0 违规，`flutter analyze` 无问题，
  `flutter build windows` Release 成功；无模型调用（0 tokens）。
- **未验证/限制**：只覆盖四个只读工具；Rust/Python/TypeScript 仅到 preset+配置
  路径，缺真实 server 运行证据（本机缺 Rust analyzer component/pyright/
  typescript-language-server）；非 Dart 写操作、completion/code actions/format/
  workspace symbols/diagnostics、常驻 LSP、UI 配置、其他平台均未做/未测。
- **回滚**：revert 本批 feature commit 即回旧 Dart-only client；关闭/不配置自定义
  server 时，非内置扩展明确 error，不影响 Dart。详细证据见 quality §4.49。
