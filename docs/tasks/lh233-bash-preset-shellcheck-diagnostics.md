# LH-233 编程助手长程任务卡：Bash preset 的 shellcheck 诊断证据与安装提示

> 状态：**已完成（2026-12-21）**。仓库原有 built-in `bash`/Bash/Shell preset 已
> 存在；本轮通过真实 bash-language-server 5.8.1 + shellcheck 0.12.0 验证其符号、
> 合法0诊断与坏脚本真实诊断，补齐安装提示中的 shellcheck 依赖并加强原测试。
> 未新增第二条 preset、未入库二进制/依赖。

## 1. 真实工具与分流

- 临时 npm 安装 `bash-language-server@5.8.1`（MIT，36 packages，仅
  `/tmp/slh-bash-ls-5.8.1`，ignore-scripts）；官方 CLI `bash-language-server
  start` 为 stdio。Node v24.21.0。
- 无 shellcheck 时探针：合法 Bash fixture（`greet()` + local name + printf/
  greet world）`code_symbols` 成功（Bash/Shell symbol outline，Function greet、
  Variable name、sha 不变）；`code_diagnostics` 合法 0 诊断约709ms；但坏
  `if true then` 脚本同样显示 `No diagnostics matched.`（false clean）。
- 临时官方 shellcheck v0.12.0（GPLv3，仅 `/tmp/slh-shellcheck-0.12.0`，zip内
  `shellcheck.exe --version 0.12.0`）。注意仅把该目录放进工具注册 env map
  不改变已启动 Node server 继承的 PATH；让 test 进程实际 PATH 前置
  `/tmp/slh-shellcheck-0.12.0` 后，坏脚本约864ms返回 4 条真实诊断：
  `ERROR sample.sh:2:1 [SC1073] Couldn't parse this if expression...`、
  `WARNING sample.sh:2:9 [SC1010] Use semicolon or linefeed before 'then'...`、
  `ERROR sample.sh:4:1 [SC1050] Expected 'then'.`、
  `ERROR sample.sh:4:1 [SC1072] Expected 'then'. Fix any mentioned problems...`；
  合法脚本约870ms仍为0诊断。shellcheck 直接 CLI 对同一坏文件亦返回 SC1073/
  SC1010/SC1050/SC1072，独立佐证。
- 核对：原 registry 已存在 `_BuiltinPreset id:'bash' displayName:'Bash/Shell'
  command:'bash-language-server' args:['start'] languageIds .sh/.bash→shellscript
  pathEnvironmentKey SLH_BASH_LANGUAGE_SERVER_PATH`，并有旧真实测试（只检查
  合法0诊断）。本轮一度误加重复 Bash preset/test，实测标题为既有
  Bash/Shell/既有preset生效而新重复条目不可达；已移除重复定义/重复测试，
  不把错误尝试接入成品。无新 preset id，原 preset 保留。

## 2. 变更与测试

- `language_server_registry.dart` 现有 Bash installHint 从只提
  `bash-language-server` 改为同时要求
  `shellcheck (https://github.com/koalaman/shellcheck/releases) so diagnostics work`；
  command/args/语言映射/env 名不变。无新依赖/权限/存储/prompt。
- `multi_language_preset_servers_test.dart` 原 Bash test 改名并增强：
  条件同时 `_presetAvailable('bash-language-server','SLH_BASH_LANGUAGE_SERVER_PATH')`
  与 `_presetAvailable('shellcheck','SHELLCHECK_PATH')`（缺任一提前返回，沿用
  既有真实 preset 条件约定）；合法符号/0诊断/源内容断言保留，随后写坏脚本
  再调 `code_diagnostics` 断言 server Bash/Shell、SC1073/SC1010/SC1050/SC1072。
- 真实定向命令：test 进程 PATH 前置临时 shellcheck 目录，
  `SLH_BASH_LANGUAGE_SERVER_PATH=<temp .cmd>`、`SHELLCHECK_PATH=<temp exe>`，
  `dart test ... --name 'Bash built-in uses real bash-language-server and shellcheck diagnostics'`
  → 3s 1/1通过（使用 registry 原 command 映射解析到临时 `.cmd`）。
- 计数不变：总497（domain89/contracts2/adapters301/UI38/app67），format184/
  arch95；临时 bashls/shellcheck/release JSON/探针 test 已清理。

## 3. 限制、成本、回滚

- 限制：shellcheck 是 bash-language-server diagnostics 的外部依赖；缺失时服务器
  仍可启动/符号可用但可能对坏脚本报0诊断。本轮只在 installHint 文档要求安装，
  未加运行时 shellcheck 探测/gate 或自动安装；只测单合法/坏 `.sh` fixture
  的 symbols+diagnostics，不声称 `.bash`、全部语法/hover/completion/format；
  仅 Windows 实测。无 shellcheck 的 false-clean 是外部工具限制，不能称全语言
  Bash 诊断完整支持。
- 后续对齐：LH-234 已为可信内置 Bash preset 加缺失 shellcheck 时的 fail-closed
  guard（仍不自动安装，不做任意 shell 执行）；本条“未加运行时 guard”仅描述
  LH-233 当轮状态。
- 成本：只更新安装提示与既有条件 test；无依赖/网络测试/后台；临时 GPLv3
  shellcheck 仅验证不交付、仓库不捆绑/分发。
- 回滚：回滚 Bash installHint 与测试增强/文档即回 LH-232；无依赖/schema/存储迁移。

## 4. 验证与提交

- 定向：修改文件 `dart format`/`dart analyze` 无问题；带临时 bashls/shellcheck
  env/PATH 的 Bash 真实 test 3s 1/1通过。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过；无 bashls/
  shellcheck PATH/env 时条件真实 test 提前返回）：architecture95 文件0违规、
  `flutter analyze` 无问题、format184 文件0改；domain89、contracts2、adapters301、
  UI38、app67，总计 **497** 测试；Windows Release 成功（50.0s）。
- 本地提交（未 push/tag）：`e288a9c` —
  `test: verify Bash LSP diagnostics require shellcheck`；随后 docs 收尾提交。
