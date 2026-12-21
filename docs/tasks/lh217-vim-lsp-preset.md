# LH-217 编程助手长程任务卡：Vimscript 内置 LSP 预设（附 XML/Solidity 调查）

> 状态：**已完成（2026-12-21）**。临时真实 `vim-language-server@2.3.1`（MIT）
> 通过有效/无效 Vimscript diagnostics；加入 built-in `vim` preset
> （`vim-language-server --stdio`，`.vim`，`SLH_VIM_LANGUAGE_SERVER_PATH`）。
> 同轮 XML/Solidity 候选未满足统一契约，不接入。

## 1. 目标与范围

- `language_server_registry.dart` built-in presets 增 `vim`：id `vim`、display
  `Vimscript`、command `vim-language-server`、args `['--stdio']`、
  languageIds `{'.vim':'vim'}`、path env `SLH_VIM_LANGUAGE_SERVER_PATH`、
  安装提示 `npm i -g vim-language-server`。
- 标准只读 LSP/既有超时/输出/权限边界复用；server 缺失明确 unavailable，不自动
  安装；无新依赖/pubspec/工具/schema/prompt/存储。
- 限制说明：该 server 的 `code_symbols` 请求可成功返回 (`isError=false`) 但实际
  `No document symbols returned.`（0 symbols）；测试只断言 outline 头/源 hash，
  不宣称丰富符号。主要价值为真实 syntax diagnostics。

## 2. 测试与真实证据

- `multi_language_preset_servers_test.dart` 增1条件真实 Vim 测试（PATH 有
  vim-language-server 或 env 指定才运行）：fixture `plugin.vim` 有 `function!
  Greet(name) abort`/`command! Hello...`。
  - `code_symbols` isError=false，outline 含 `Vimscript symbol outline (LSP
    documentSymbol via vim-language-server` 与 file sha256，源 hash 未变（实际
    0 symbols，未伪造成发现符号）；
  - 合法文件 `code_diagnostics` isError=false 含 `No diagnostics matched.` 与
    `server: Vimscript (vim-language-server)`；
  - 写坏 `function! Broken(\n  echom "x"\n` 后 diagnostics isError=false 含
    `[vimlsp] unexpected token` 与同一 server 标记。
- 真实外部工具：temp npm `--ignore-scripts` 安装 `vim-language-server@2.3.1`
  （MIT，仅验证不入依赖）；无 `--stdio` 启动会报 Connection input stream
  not set，按 LSP 标准加 `--stdio` 后 probe/带 env 测试通过。adapters289→290，
  总475→**476**；format180/arch92 不变。
- 调查未接入：
  - `@xml-tools/language-server@1.1.2`（Apache-2.0）：package 无 bin，只提供
    `lib/server.js` 的 `SERVER_PATH` API；内置预设无法假定全局 node_modules 路径，
    需额外 wrapper/绝对路径，未接入。
  - `solidity-language-server@0.0.3`（MIT）：bin 存在但需 `--stdio`；真实
    `code_symbols` isError=true `does not advertise documentSymbolProvider`；
    Counter.sol 与坏合约 diagnostics 均 `No diagnostics matched.`；无有效符号/
    错误信号，未接入。

## 3. 成本、回滚

- 成本：仅 built-in preset 常量+条件真实测试；server 未安装无进程/无 token；
  仅 Windows/Node v24.21.0 临时验证，不是跨平台/全 Vimscript 语法保证。
- 回滚：删除 vim preset/测试/文档即回 LH-216；无依赖/schema/存储迁移。

## 4. 验证与提交

- 定向：修改文件 `dart format`/`dart analyze` 无问题；带临时真实
  `SLH_VIM_LANGUAGE_SERVER_PATH` 的 Vim 条件测试 1/1 通过（初跑修正测试期望的
  displayName `Vimscript` 后通过，未改生产能力/断言边界）。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture92
  文件0违规、`flutter analyze` 无问题、format180 文件0改；domain87、contracts2、
  adapters290、UI38、app59，总计 **476** 测试；Windows Release 成功（29.2s）。
- 本地提交（未 push/tag）：`5f2683e` — `feat: add Vimscript language server preset`；
  随后 docs 收尾提交。
