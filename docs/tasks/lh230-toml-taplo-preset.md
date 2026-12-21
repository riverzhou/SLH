# LH-230 编程助手长程任务卡：TOML 内置 preset（真实 taplo 验证）

> 状态：**已完成（2026-12-21）**。新增 built-in TOML preset，暂时下载官方
> taplo 0.10.0 Windows x86_64 二进制到系统 temp 并经真实 LSP stdio 探针验证
> symbols/合法与坏 TOML 诊断；测试固化真实回归，仓库不捆绑二进制/不新增依赖。

## 1. 目标与实际证据

- 来源：官方 GitHub release
  <https://github.com/tamasfe/taplo/releases/download/0.10.0/taplo-windows-x86_64.zip>
  （API tag 0.10.0，约5.18MB zip；临时解压 taplo.exe 约13.7MB，`taplo --version`
  输出 `taplo 0.10.0`；`taplo lsp --help` 有 stdio 子命令与 `--no-auto-config`）。
  仅系统 temp 获取运行并已删除；未入仓库/pubspec/运行时/全局 PATH。
- 探针（临时可信 `SLH_LSP_SERVERS` custom server，args
  `lsp --no-auto-config stdio`）：对 pyproject TOML fixture
  （project name/version/requires-python + tool.demo.enabled）返回
  `TOML symbol outline (LSP documentSymbol via taplo language-server)` 7 shown
  of7 symbols（Object project/String name/etc），hash 不变；合法文件
  `No diagnostics matched.`；改坏为 `[project`/`name="broken"` 后
  `ERROR pyproject.toml:1:9 [Even Better TOML] expected "]"`。
- 生产：language_server_registry.dart 新 `_BuiltinPreset`：
  id `toml`、displayName `TOML`、command `taplo`、args
  `['lsp','--no-auto-config','stdio']`、languageIds `{'.toml':'toml'}`、
  pathEnvironmentKey `SLH_TOML_LANGUAGE_SERVER_PATH`、installHint 指向
  官方 releases 或设置该 env。`--no-auto-config` 禁止自动搜索工作区 taplo
  配置；命令仍由可信 registry/env/内置 preset 决定，不从 workspace 注入。
  无新依赖/权限/工具/schema/存储/prompt。

## 2. 测试与边界

- `multi_language_preset_servers_test.dart` 新增
  `TOML built-in uses real taplo for symbols and diagnostics`：
  `_presetAvailable('taplo','SLH_TOML_LANGUAGE_SERVER_PATH')` 条件真实测试；
  fixture pyproject.toml；调用内置 default tools（不需要 SLH_LSP_SERVERS custom）
  确认 `code_symbols` isError=false/title taplo/Object project/String name/
  Boolean enabled/file sha256不变；`code_diagnostics` 合法为 server TOML
  (taplo)/No diagnostics matched；源改为坏 TOML 后返回 server TOML(taplo)/
  `ERROR pyproject.toml:1:9`/`[Even Better TOML]`/`expected "]"`。
  真实运行带临时 env `SLH_TOML_LANGUAGE_SERVER_PATH=C:/.../taplo.exe`，24s过。
- 未设置 taplo PATH/env 的默认测试会提前返回（沿用既有真实 preset 测试条件
  约定）；本次无额外 env 的全量套件可能不计入该条件测试执行。
  adapters300→**301**、总495→**496**；format184/arch95 不变。
- 临时探针 test 文件已删除；taplo程序/zip/release JSON 已清理；无新依赖。

## 3. 成本、限制、回滚

- 成本：新增 preset 仅在可信注册表匹配 `.toml` 时可用；未自动启动/安装/
  下载/常驻索引；不内置二进制；内置命令无额外权限提升。
- 限制：只验证单个 pyproject 风格 TOML 的 documentSymbol 与 diagnostics；
  未验证 hover/completion/format/rename、全部 TOML 语法、schema 验证/远程
  schema 行为；`--no-auto-config` 关闭自动配置搜索，不代表网络沙箱；taplo
  需用户自行安装或设置 SLH_TOML_LANGUAGE_SERVER_PATH；仅 Windows 实测。
- 回滚：移除 preset/真实测试/文档即回 LH-229；无依赖/schema/存储迁移。

## 4. 验证与提交

- 定向真实：临时 env `SLH_TOML_LANGUAGE_SERVER_PATH` 指向官方 taplo.exe 时
  `TOML built-in uses real taplo for symbols and diagnostics` 24s 1/1 通过。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过；未安装 taplo 时
  该条件真实 test 沿用既有约定提前返回）：architecture95 文件0违规、
  `flutter analyze` 无问题、format184 文件0改；domain89、contracts2、adapters301、
  UI38、app66，总计 **496** 测试；Windows Release 成功（29.4s）。
- 本地提交（未 push/tag）：`3827eca` —
  `feat: add TOML built-in preset for taplo LSP`；随后 docs 收尾提交。
