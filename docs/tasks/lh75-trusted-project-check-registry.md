# LH-75 编程助手长程任务卡：任意语言可信项目检查注册表

> 状态：**已完成（2026-12-21）**。本轮用户再次要求以“完善、完备、强大的编程
> 助手”为阶段目标，覆盖所有编程语言、自主排期并持续执行。本卡是已确认 Stage C
> 内的一个独立小步，不新增路线或权限。

## 1. 目标

让没有内置 manifest 发现器的编程语言，也能通过**可信进程环境**接入同一项目
检查/证据闭环，而不是只能临时猜 bash 命令：

1. `SLH_PROJECT_CHECKS` 严格 JSON 配置（`checks` 数组，最多 64 项）；每项
   `id`、`kind`、`command`，可选 `manifest`。
2. 仅来自用户进程环境/嵌入覆盖；工作区文件、README、AGENTS、模型输入不能提供
   命令。任何非法配置、重复 id、内置 id 冲突、manifest 逃出发现目录都 fail-closed。
3. `manifest` 相对本次发现目录存在时才显示，省略则始终显示；`project_checks`
   列出真实命令与来源，`run_check` 通过既有真实 bash/证据管道执行。
4. 自定义项不支持 `test_filter`/内置测试摘要；保留退出码、timeout、后台 handoff、
   attempts、日志与 evidence。
5. 测试覆盖真实 pass/fail、manifest/workdir 门控、配置拒绝、冲突、不可过滤；
   文档、质量记录与本地提交闭环；无新依赖。

## 2. 授权、边界与不做

- 授权：沿用用户对本次编程助手长程目标的总体批准与夜间本地 commit 授权；
  **不 push/tag/改历史**。
- 不做：从工作区发现命令、自动下载/安装工具链、新增语言服务器、键鼠/桌面输入、
  持久化/UI 配置、任意 WorkspaceEdit/resource ops、新 provider/模型/依赖。
- 配置是可信用户输入，允许 bash 语法；命令仍在既有显式 edit 工具面内、以
  workspace/workdir 为 cwd 运行。未知/非法环境配置对 `project_checks`/`run_check`
  fail-closed，但不应影响 read/edit 等其他工具。

## 3. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-75.1 | 严格可信配置解析 | 64KiB/64 项/字段白名单/类型/字符集/路径/重复 id 拒绝；仅环境来源 | **已完成** |
| LH-75.2 | discovery + run_check 接入 | manifest 存在门控、workdir 相对、符号链接逃逸/非文件/内置冲突拒绝；真实 pass/fail/evidence | **已完成** |
| LH-75.3 | 门禁与收尾 | 新增 5 组测试；format/analyze/architecture/全量测试/Windows 构建；任务卡/ADR/质量/路线/README/AGENTS；本地 commit | **已完成** |

## 4. 成本、风险与回滚

- R1：新增能力默认完全关闭；仅 `project_checks` 工具 description 增加一行提示
  （见 quality §4.102），无新增 prompt 资产/schema 属性/常驻后台。
- 安全：命令源只来自可信进程环境；工作区只能通过 manifest 是否存在影响该项出现。
  解析失败不降级；manifest 解析真实路径并在逃出发现目录时拒绝；自定义 id 不可
  伪用内置 `test_filter` 逻辑。
- 风险：`command` 是可信用户的任意 shell 命令，等同用户显式运行 bash；文档明确
  不要把秘密放配置/输出；缺真实其他语言工具链验证的地方如实标注。
- 回滚：自定义解析/测试与文档可整体 revert；不设 `SLH_PROJECT_CHECKS` 立即回到
  原先内置发现行为。

## 5. 交付结果

- 新文件 `packages/slh_adapters/lib/src/code/trusted_project_checks.dart`：
  `TrustedProjectCheckRegistry.fromEnvironment` 严格解析；新增
  `packages/slh_adapters/test/code/trusted_project_checks_test.dart` 5 个测试。
- `workspace_read_only_tools.dart`：`project_checks`/`run_check` 使用环境中的
  可信定义；manifest 相对发现目录并校验普通文件/符号链接 containment；拒绝 id
  与已发现内置检查冲突；`isCustom` 不进入 `test_filter`。
- 源码/配置失败均带 `SLH_PROJECT_CHECKS` 前缀；输出来源
  `SLH_PROJECT_CHECKS (manifest: …)`，evidence `source` 同步；未设置时旧行为兼容。
- 新增 ADR 0009；README/AGENTS/roadmap/architecture/quality 同次同步。
- 验证：**285 测试通过**（domain43/contracts2/adapters188/UI29/app23）；格式
  130 文件无待改、架构 67 文件 0 违规、`flutter analyze` 无问题、Windows Release
  构建通过。无新依赖；无真实其他语言 runner/模型调用。
- 本地提交（未 push/tag）：`19e4a5e` — `feat: add trusted project check registry`；
  本卡收尾文档见随后 `docs: close LH-75 trusted project checks batch` 提交。

## 6. 未验证与后续候选

- 仅本机真实执行合成 manifest 下的 bash 命令（真实 pass/fail/证据/manifest
  workdir 门控）；Ruby/PHP/Swift/Elixir 等真实工具链未安装验证，不声称已通过。
- 自定义检查不提供结构化 test summary/test_filter/coverage，不自动安装/发现命令，
  无 UI 配置；后续可各自立卡。
- 剩余路线仍为 C4 受控输入（需独立 ADR/确认）、LSP resource operations/更高级
  长任务/子代理等，不能因本卡自动视为已获许可。
