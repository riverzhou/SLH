# LH-214 编程助手长程任务卡：Svelte 内置 LSP 预设

> 状态：**已完成（2026-12-21）**。临时真实 `svelte-language-server@0.19.2`
> （MIT）通过 symbols/诊断；加入 built-in `svelte` preset
> （`svelteserver --stdio`，`.svelte`，`SLH_SVELTE_LANGUAGE_SERVER_PATH`）。

## 1. 目标与范围

- `language_server_registry.dart` built-in presets 增 `svelte`：id `svelte`、
  display `Svelte`、command `svelteserver`、args `['--stdio']`、
  languageIds `{'.svelte':'svelte'}`、path env
  `SLH_SVELTE_LANGUAGE_SERVER_PATH`、安装提示
  `npm i -g svelte-language-server`。`.svelte` 为已有扩展路由，无需新选择字段。
- 标准只读 LSP 工具/原有 capability/timeout/输出边界复用；server 缺失明确
  unavailable，不自动安装/执行构建；不新增依赖/pubspec/工具/schema/prompt/
  权限/存储。Node24 兼容性由临时真实 probe 确认（`--stdio` 必须）。

## 2. 测试与真实证据

- `multi_language_preset_servers_test.dart` 增1条件真实测试（PATH 有
  svelteserver 或 env 指定才运行）：`_fixture` `App.svelte` 含 script 内
  `let count=0`/`function increment(){count+=1}` 与
  `<button on:click={increment}>Count: {count}</button>`。
  - `code_symbols`（timeout30000）成功含 `Svelte symbol outline (LSP
    documentSymbol via svelteserver`、`Variable count`、`Function increment`、
    `Field button`、`file sha256:$hash`；源 hash 未变；
  - 合法组件 `code_diagnostics` isError=false 含真实 `event_directive_deprecated`、
    `legacy_mode_deprecated` 警告与 `server: Svelte (svelteserver)`；
  - 写坏 Svelte `let broken = ;` + 未闭合 `{#if count}` 后 diagnostics
    isError=false 含 `js_parse_error`、`Expression expected.`、server 标记。
- 真实外部工具：temp npm `--ignore-scripts` 安装
  `svelte-language-server@0.19.2`（MIT；仅验证不入依赖）；`svelteserver --stdio`
  probe 输出上述 symbols/警告/ERROR；带 env 定向测试4s passed。
- adapters288→289，总473→**474**；format180/arch92 不变。

## 3. 限制、成本、回滚

- 限制：真实验证仅 Windows Node v24.21.0 + svelte-language-server@0.19.2 的
  简单 Svelte 组件；legacy 写法在测试版本产生两条真实 deprecation 警告（不是
  假装无诊断），未验证 Svelte5 runes/TypeScript/preprocess/其他框架/完整构建/
  svelte.config/跨平台；不自动安装。
- 成本：仅 built-in preset 常量+条件真实测试；server 未安装无进程/无 token。
  回滚：删除 svelte preset/测试/文档即回 LH-213；无依赖/schema/存储迁移。

## 4. 验证与提交

- 定向：修改文件 `dart format` 0改、`dart analyze` 无问题；带临时真实
  `SLH_SVELTE_LANGUAGE_SERVER_PATH` 的 Svelte 条件测试 1/1 通过（4s）。
- 全量（默认 env，未设 SLH_* gates/server 路径）：architecture92 文件0违规、
  `flutter analyze` 无问题、format180 文件0改；domain87、contracts2、UI38、
  app58、Windows Release（28.9s）通过。adapters 首次完整运行一个真实 UIA
  expand/collapse 用例 Expand 后未读到 `Dropdown open` 失败；隔离复跑通过（1s），
  随后默认完整复跑 **02:57 +289 passed**。总计 **474** 测试。
- 本地提交（未 push/tag）：`7fab35f` — `feat: add Svelte language server preset`；
  随后 docs 收尾提交。
