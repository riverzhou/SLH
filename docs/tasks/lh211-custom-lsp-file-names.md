# LH-211 编程助手长程任务卡：可信自定义 SLH_LSP_SERVERS 的 file_names

> 状态：**已完成（2026-12-21）**。把 LH-210 的内置 Dockerfile basename 路由
> 推广到用户可信进程环境 `SLH_LSP_SERVERS`：可选 `file_names` 字符串数组按
> 精确 basename 选择扩展名缺失文件，extensions 或 file_names 至少一个非空。

## 1. 目标与范围

- `language_server_registry.dart` 自定义 schema：
  - 新增可选字段 `file_names`（非空数组、最多32个、字符串、trim+lower、长度
    ≤120，仅 `[a-z0-9_+.-]`，不能含 `/`/`\`/`..` 路径语义，因此不能从工作区
    选择路径/命令）；按小写 basename 全局去重，跨 server 重复报
    `Duplicate custom language server file name: <name>.`。
  - `extensions` 变为可选/可与 file_names 并用；保持原扩展名格式/上限/全局重复
    校验；两者均无或均空报 `requires non-empty extensions or file_names`。
  - `language_id` 同时映射所有 extensions 和 file_names；`language_ids` 可分别
    映射扩展名或 basename（key 必须在对应列表中；缺映射报 missing mapping(s)），
    单目标与多目标均仍要求显式提供 language_id 或 language_ids（错误清晰）。cmd/args/
    env/workspace 不可被 JSON 指定，保持原有信任边界。
  - Custom `LanguageServerSpec.fileNames` 传入并不可变；registry supportsPath /
    serverForFile / languageIdForPath / didOpen languageId / diagnostics 文件过滤
    自动覆盖 filename（LH-210 的泛化路径），无需另写路由。
- 非目标：不改 built-in Dockerfile 预设/命令、不加新 provider/依赖/工具/prompt/
  权限/存储；不允许目录/通配/正则/相对路径 file_names；custom `manifest_files`
  语义与自动 manifest 选择不变；不声称所有扩展名缺失语言开箱支持（仍需用户
  可信配置真实 LSP server）。

## 2. 测试与真实证据

- `multi_language_lsp_test.dart` `trusted SLH_LSP_SERVERS file_names routes
  extensionless basenames`：临时 fake LSP server（既有 Dart fakewire）配置仅
  `file_names:['Taskfile']` + `language_id:'taskfile-lang'`（无 extensions）；
  真实 `code_symbols` 成功含 TaskfileFake symbol/Class FakeThing/file sha256；
  `code_diagnostics` 成功含 TaskfileFake diagnostics；wire log languageId 全部为
  taskfile-lang；源文件未变（hash）。
- 既有 `SLH_LSP_SERVERS rejects malformed...` 增加4个反例：跨 server 大小写
  `Taskfile`/`taskfile` 重复；file_names 非数组；`../Taskfile` 路径拒绝；仅
  file_names 缺 language_id/language_ids；均返回受控配置错误（不启动 server）。
- 回归：既有 `trusted SLH_LSP_SERVERS adds a language and passes
  languageId/options` 通过（extensions 路径不变）。adapters286→287，总470→**471**；
  format180/arch92 不变。

## 3. 限制、成本、回滚

- 限制：file_names 仅 basename 精确匹配（大小写不敏感），不是 glob/目录；错误
  仅作为可信配置错误在工具调用时返回，不记录命令/环境；未做真实第三方
  extensionless server 的运行验证（fakewire 检验 languageId/路由/诊断链），
  LH-210 的真实 docker-langserver 已覆盖 built-in 的文件名+真实 server 链；
  仅 Windows 实测。
- 成本：仅解析已存在进程环境 JSON + 查找 Map，无新依赖/外部服务/存储；关闭配置
  无行为变化。回滚：删除 file_names 解析/映射/测试/文档字段即可回 LH-210；无
  schema 数据迁移。

## 4. 验证与提交

- 定向：修改文件 `dart format` 0改、`dart analyze` 无问题；新
  `trusted SLH_LSP_SERVERS file_names routes extensionless basenames` 1/1、
  扩展 malformed 拒绝测试1/1、既有 extensions custom server 测试1/1通过。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture92
  文件0违规、`flutter analyze` 无问题、format180 文件0改；domain87、contracts2、
  adapters287（默认 `dart test`）、UI38、app57，总计 **471** 测试；Windows
  Release 成功（50.8s）。两次全量构建时间波动与改动的测试/代码无必然关系，按实记录。
- 本地提交（未 push/tag）：`71cb858` —
  `feat: support file_names in trusted custom language servers`；随后 docs 收尾提交。
