# LH-213 编程助手长程任务卡：Prisma 内置 LSP 预设（含 SQL 候选调查）

> 状态：**已完成（2026-12-21）**。临时真实 `@prisma/language-server@31.13.0`
> 通过 symbols/合法零诊断/非法真实诊断；加入 built-in `prisma` preset
> （`prisma-language-server --stdio`，`.prisma`，`SLH_PRISMA_LANGUAGE_SERVER_PATH`）。
> 同轮调查的 `sql-language-server@1.7.1` 在 Node24 启动失败，未接入。

## 1. 目标与范围

- `language_server_registry.dart` built-in presets 增 `prisma`：id `prisma`、
  display `Prisma`、command `prisma-language-server`、args `['--stdio']`、
  languageIds `{'.prisma':'prisma'}`、path env
  `SLH_PRISMA_LANGUAGE_SERVER_PATH`、安装提示
  `npm i -g @prisma/language-server`。无需新 routing 字段（.prisma 是普通扩展）。
- 仅标准只读 LSP 工具可用，复用现有 capability/timeout/输出边界；server 缺失
  如实 unavailable，不自动安装、不执行数据库/迁移/Prisma CLI 命令；不新增
  provider/依赖/pubspec/工具/schema/prompt/权限/存储。
- SQL 候选调查：`sql-language-server@1.7.1`（MIT）temp npm `--ignore-scripts` 安装
  后运行 CLI 立即报 `ERR_PACKAGE_PATH_NOT_EXPORTED`（其依赖内部
  `vscode-languageserver-protocol/lib/common/protocol` 无法在 Node v24.21.0 导出），
  未取得真实 symbols/diagnostics，故不加入 registry、不弱化测试、不写空 preset。

## 2. 测试与真实证据

- `multi_language_preset_servers_test.dart` 增1条件真实测试（PATH 有
  prisma-language-server 或 env 指定时才运行）：`_fixture` `schema.prisma`：
  `datasource db { provider="sqlite" }`（Prisma7 fixture 不含已废弃 `url`）、
  `generator client { provider="prisma-client-js" }`、`model User` 3字段。
  - `code_symbols` 成功含 `Prisma symbol outline (LSP documentSymbol via
    prisma-language-server`、`Struct db`、`Function client`、`Class User`、
    `file sha256:$hash`；源 hash 未变；
  - `code_diagnostics` 合法 fixture `isError=false` + `No diagnostics matched.`；
  - 写坏 schema `'model Broken {\n  id Int @id\n  missingType Missing\n'` 后
    diagnostics isError=false 含 `Error validating`、`This line is invalid.`、
    `server: Prisma (prisma-language-server)`（真实输出3条ERROR）。
- 临时真实 server：npm 安装 `@prisma/language-server@31.13.0`（Apache-2.0，
  `--ignore-scripts`，仅 temp 不入依赖）；初次 probe 未传 `--stdio` 时 server
  选择 IPC 后立即关闭输出（adapter 报 closed its output），按 server 源码/CLI
  加 `--stdio` 后通过上述真实 symbols/diagnostics；带 env 定向测试 1s passed。
- adapters287→288，总472→**473**；format180/arch92 不变（仅 modified 文件）。

## 3. 成本、限制、回滚

- 限制：真实验证仅 Windows Node v24.21.0 + `@prisma/language-server@31.13.0` 的
  简单 schema（3 symbols）；server 版本演进可能改变 schema 警告（例如 Prisma7
  已不接受 datasource `url`，fixture 因此省 url）；未验证所有 schema 语法、
  completion/rename/format、数据库连接、大 schema、其他平台；只读 tools 不强于
  现有 LSP 契约；没有自动安装。
- 成本：仅 built-in preset 常量+条件真实测试；用户未安装 server 不启动进程/无
  token。回滚：删除 prisma preset/测试/文档即回 LH-212；无依赖/schema/存储迁移。

## 4. 验证与提交

- 定向：修改文件 `dart format` 0改、`dart analyze` 无问题；带临时真实
  `SLH_PRISMA_LANGUAGE_SERVER_PATH` 的 Prisma 条件测试 1/1 通过。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture92
  文件0违规、`flutter analyze` 无问题、format180 文件0改；domain87、contracts2、
  adapters288（默认 `dart test`）、UI38、app58，总计 **473** 测试；Windows
  Release 成功（30.2s）。
- 本地提交（未 push/tag）：`f642f62` — `feat: add Prisma language server preset`；
  随后 docs 收尾提交。
