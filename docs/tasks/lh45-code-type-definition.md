# LH-45 编程助手长程任务卡：code_type_definition 类型定义定位

> 状态：**已完成（2026-12-20）**。承接 LH-44 的 code_implementation/LSP navigation
> 公共路径；用户授权长程目标自动排期。本卡新增只读 `code_type_definition` 工具
> （真实 `textDocument/typeDefinition`），用于定位变量/表达式的声明类型。

## 1. 目标

1. `language_server_client.dart` 增 `readTypeDefinitions`：capability
   `typeDefinitionProvider` + `textDocument/typeDefinition`，复用
   `_withLanguageServerDocumentConnection`/`_parseLspLocations`（Location/
   LocationLink/null）。
2. `_readOnlyTools` 增 `code_type_definition`（readOnly、12000 字符；schema 复用
   path/line/column + max_items 1..100 + timeout_ms 1000..60000）；仅在 edit 工具面。
3. `_codeNavigation` 增 typeDefinitions 分支，复用输入校验/canonical 路径/SHA-256/
   去重/截断/12000 裁剪；头/Summary/空结果/error 标签使用 type definitions /
   textDocument/typeDefinition；不写文件/不改 observed hash。
4. **证据/收尾**：真实 gopls fixture（Speaker 接口、var s Speaker = Dog{}）
   验证变量/用法 → Speaker 类型定义位置与 hash；Dart analyzer 能力声明但测试位置
   返回空结果如实记录（不伪造）；旧工具回归/全量门禁/文档。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-45.1 | client/tool/navigation branch | 真 textDocument/typeDefinition；capability 门；标签/空结果正确；readonly 不暴露 | **已完成** |
| LH-45.2 | 真实自动测试 | Go gopls 变量/用法 range=3:6-3:13/hash/1 shown of1；旧导航/验证测试通过 | **已完成** |
| LH-45.3 | 收尾 | 任务卡/quality/README/AGENTS/roadmap/architecture、全量门禁、本地 commit、干净树 | **已完成** |

## 3. 明确不做

- 不改 code_definition/code_references/code_implementation 语义；不写文件/不应用
  WorkspaceEdit/不改 observed hash；不新增依赖/ADR/常驻 server。
- 不保证每个 LSP 都声明或实现 typeDefinitionProvider；未声明按能力门 error；
  Dart analyzer 返回空是 server 行为，不伪造成找到位置。

## 4. 成本/风险/回滚

- R1：新增 tool description 562 字符 + 复用四参数 schema；仅在既有编辑/观察模式
  的只读工具面多一个类型定义导航工具；无新依赖/常驻 prompt 资产。
- 风险：typeDefinition 是可选 LSP capability，Dart analyzer 实测返回空；Go
  gopls 真实验证。回滚 revert feature commit，旧工具不变。

## 5. 交付结果

- **已落地**：`language_server_client.dart` 增只读 `readTypeDefinitions`
  （capability typeDefinitionProvider + textDocument/typeDefinition，复用 fresh
  document session/清理/Location 解析）；工具面新增 `code_type_definition`
  （readOnly、12000、path/line/column + max_items/timeout_ms）；`_codeNavigation`
  增 typeDefinitions 分支，复用校验/hash/去重/截断/12000；头/Summary/空结果/
  error 标签 type definitions/`textDocument/typeDefinition`；不写文件/不改
  observed hash。新 tool description 562 字符；无新依赖/ADR。
- **证据**：`code_navigation_test.dart` 新增1测试→**234 测试**
  （domain38/contracts2/adapters150/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可）：真实 gopls fixture
  `var s Speaker = Dog{}`：line12 col6 变量 → Speaker `range=3:6-3:13`、
  source/target sha256、`Summary: 1 shown of 1 type definition`、无绝对路径；
  line13 col10 用法 → 同 range；validation 测试包含新工具（readonly 不含、edit
  工具集含、缺路径/越界/非法行列/非 Dart error 一致）；旧 definition/references/
  implementation/超时测试保持通过。Dart 探针对 Shape 变量/用法/类型名/方法等
  `.local` 测试位置均返回 `No type definition found at that position.`（未报
  capability 错误但无非空目标；Dart 非空 typeDefinition 未验证）。
- **限制/未验证**：仅 Go gopls 真实验证非空 typeDefinition；Dart 返回空；其它
  server 未验证，未声明 capability 时按能力门 error；Windows 实测，其它平台未测。
- **本地提交（未 push/tag）**：`e9ee8dd` — `feat: add code_type_definition LSP
  navigation`；本卡收尾文档另见随后 `docs: close LH-45 ...` 提交。
