# LH-79 编程助手长程任务卡：可信 LSP server 的 manifest 自动选择

> 状态：**已完成（2026-12-21）**。本轮沿用编程助手长程总体授权；扩展既有
> `SLH_LSP_SERVERS` 只读配置接缝，让任意语言的自动代码智能不依赖内置 manifest
> 清单；不增加命令来源、权限、依赖或写能力。

## 1. 目标

此前自定义语言 server 仅能按扩展名显式路径路由；`code_workspace_symbols` 省略
path 与 `code_diagnostics` 省略 paths/目录自动扫描仍只看固定内置 manifest
（go.mod/Cargo/Python/TS/C/C++/pubspec），自定义语言会回退 Dart 或无法自动选。

新增可信进程环境 `SLH_LSP_SERVERS` server 条目可选 `manifest_files`：

1. 数组（1–16 项），每项为工作区相对文件路径（≤240 字符、无控制字符、拒绝绝对/
   盘符/空段/`.`/`..`，`\` 归一为 `/`）；所有自定义 server 间大小写不敏感去重；
   坏类型/空数组/重复/非法路径 fail-closed；配置总大小仍≤64KiB。
2. `_detectManifestServer` 在固定内置标记之前检查自定义 server 的 marker 文件：
   存在则选择该 server（server 不可用则明确错误）；不存在继续既有内置固定优先级
   与 Dart 回退。自定义 marker 优先与自定义扩展名覆盖一致。
3. 复用该选择的 `code_workspace_symbols`（省略 path 自动 server/seed）与
   `code_diagnostics`（目录/no paths 自动 server + 有界扫描）获得任意语言能力；
   不新增工具、不改 explicit path 路由、不改变输出/预算/权限。
4. 真实 fake LSP 覆盖自动 workspace symbol、自动诊断；补 5 组非法 manifest_files
   配置断言；全量门禁/文档/本地 commit。

## 2. 明确不做

- `manifest_files` 只决定是否选可信注册表里的 server；不从工作区读取 command/
  args/env，不按文件内容猜测、不自动下载/安装 server，不读取 marker 内容。
- 不增加新工具/prompt 资产/schema 属性；`code_workspace_symbols` 与
  `code_diagnostics` 的 tool description 未改（R1 +0），仅配置文档说明。
- 不实现资源操作/写操作/常驻 server/跨调用缓存；不改变内置固定优先级与既有
  server 选择行为；自定义 marker 文件存在但 server 不可用仍 fail-closed。

## 3. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-79.1 | 配置 schema | `LanguageServerSpec.manifestFiles`、严格 `manifest_files` 解析/路径归一/去重/上限；现有配置兼容 | **已完成** |
| LH-79.2 | 自动选择接入 | registry servers getter；`_detectManifestServer` 自定义 markers 优先；workspace symbols 与 diagnostics 自动路径真实工作 | **已完成** |
| LH-79.3 | 回归/门禁/收尾 | 新 fake LSP 自动选择测试 + 5 组非法配置断言；全量 291 测试/build/文档/commit | **已完成** |

## 4. 成本、风险与回滚

- R1：无工具 description/schema/prompt 费用（工具数量和输出契约不变）；
  新增只描述在 ADR/README 信任配置中。收益是任意自定义语言无需在内置代码中加
  manifest 分支即可获得自动 workspace symbol/诊断。
- 安全：marker 路径来自用户可信环境，严格校验；只做存在性判断（不读取内容）；
  server 可执行仍来自 registry 的 command/path，继承既有权限。不可用时明确报错，
  不静默回退；重复 marker 大小写不敏感 fail-closed，防止自动路由歧义。
- 回滚：删除可选字段/检测循环后，未设置 manifest_files 的既有行为完全不变；
  可整体 revert 本提交。

## 5. 交付结果

- `language_server_registry.dart`：`LanguageServerSpec.manifestFiles`（默认
  const []）；`server` JSON allowlist 加入 `manifest_files`；`_normalizeManifestFile`
  处理 `\`、绝对路径、盘符、空段、`.`、`..`、控制字符、长度；`_maxManifestFilesPerServer=16`；
  全局小写去重；构造时传入 unmodifiable 列表；`LanguageServerRegistry.servers`
  暴露不可变优先级列表。
- `workspace_read_only_tools.dart`：`_detectManifestServer` 先校验配置，再按
  registry 顺序检查带 `manifestFiles` 的 server 是否存在 marker（存在但不可用
  明确 error）；之后保持 pubspec/Gemfile-free 原固定 marker 顺序；返回
  `marker` 与首个 extension 供既有 workspace symbols 选择/seed 扫描与诊断扫描
  复用。
- 回归（同一 `multi_language_lsp_test.dart`）：
  1) `SLH_LSP_SERVERS rejects malformed or unsafe definitions` 增加 5 个断言：
     `manifest_files` 非数组、空数组、`../Gemfile`、`C:/Gemfile`、跨 server 大小写
     不同重复 `Gemfile`/`gemfile`；既有错误用例保持。
  2) 新 fake LSP 测试：`Gemfile` + `lib/example.fake` + 自定义 server
     `manifest_files:["Gemfile"]`；`code_workspace_symbols` 省略 path 自动选
     FakeLang（`selection: auto: Gemfile`，seed=`lib/example.fake`，返回
     `FakeThing`）；`code_diagnostics` 省略 paths 自动选 FakeLang，返回
     `FAKE_WARN`/`FAKE_ERROR`，源文件字节不变、无 `.dart_tool`。
- 全量门禁：**291 测试通过**（domain43/contracts2/adapters194/UI29/app23）、
  格式 130、架构 67、`flutter analyze` 无问题、Windows Release 成功；无新依赖。
- 文档：ADR 0008 补记、README/AGENTS/roadmap/architecture/quality §4.106。
- 本地提交（未 push/tag）：`<LH79_FEAT_HASH>` —
  `feat: add trusted LSP manifest auto-selection`；随后
  `docs: close LH-79 LSP manifest selection batch`。

## 6. 未验证与后续

- 未在真实 Ruby/Java/Elixir 等 server 上执行自动选择；用 scripted fake LSP 验证
  了 manifest 路由、workspace symbols 与 diagnostics 的端到端路径。未测试 marker
  嵌套目录的实际 server 场景（路径支持但本次只测根 `Gemfile`）。
- 未改变内置固定 marker 优先顺序；未实现 UI 配置/自动安装/常驻服务；C4 受控
  输入、LSP 写操作等其他阶段仍需独立确认。
