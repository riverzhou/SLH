# LH-234 编程助手长程任务卡：Bash 诊断缺 shellcheck 时 fail-closed

> 状态：**已完成（2026-12-21）**。LH-233 证实 bash-language-server 缺
> shellcheck 时对坏 Bash 脚本会返回 0 诊断（false clean）。本轮给可信内置
> Bash preset 增加诊断依赖标记与可操作原因；缺 shellcheck 时
> `code_diagnostics` 提前失败，不再伪报 0 诊断；依赖存在时保持正常流程。

## 1. 目标与设计

- `language_server_registry.dart`：`LanguageServerSpec` 新增可选
  `diagnosticsUnavailableReason`（默认 null，custom/其他preset不变）。
  `_BuiltinPreset` 新增可选 `diagnosticHelperCommand`/
  `diagnosticHelperInstallHint`；现有 Bash/Shell preset 标记
  `diagnosticHelperCommand:'shellcheck'` 与安装提示
  `Install shellcheck (https://github.com/koalaman/shellcheck/releases) on PATH
  so Bash/Shell diagnostics work.`。`_buildBuiltinServers` 在可信 env 下用
  既有 `_findExecutableOnPath` 检查 helper：缺时 reason =
  `Bash/Shell diagnostics require shellcheck on PATH. <installHint>`，存在则 null。
  只依据 registry 的可信 env/内置配置，不读 workspace 配置、不自动安装、不执行
  shellcheck 或任何用户脚本。
- `workspace_read_only_tools.dart` `_codeDiagnosticsLsp` 在读取文件/spawn server
  前检查 `server.diagnosticsUnavailableReason`，非null 即 `_fail(reason)` →
  `SlhToolResult.isError=true`、带可操作错误，不含 `No diagnostics matched.`。
  该路径服务单 server 与 `all_languages` 分组；符号/其他语言 server/custom
  server 不新增依赖 guard。帮助文本/安装提示已由 LH-233 说明 shellcheck 必需。
- 无新依赖/权限/存储/prompt/工具 schema；不改变 symbols 或 server 可用性判断。

## 2. 测试与证据

- `multi_language_preset_servers_test.dart` 的 `_tools` test helper 增可选
  `environment`（默认 null 保持原调用）。
- 新 test `Bash diagnostics fail closed with an actionable error when shellcheck
  is absent`（adapters301→**302**、总497→**498**）：临时 workspace/sample.sh，
  PATH 只含临时 bin，写 dummy `bash-language-server.exe` 并通过
  SLH_BASH_LANGUAGE_SERVER_PATH 指向；无 shellcheck：
  - `code_diagnostics` isError=true，包含
    `Bash/Shell diagnostics require shellcheck on PATH.` 与官方 releases URL，
    不含 `No diagnostics matched.`；
  - `LanguageServerRegistry.fromEnvironment` 的 Bash spec
    diagnosticsUnavailableReason 含 `require shellcheck`；
  - 在临时 bin 写 `shellcheck.exe` 后重建 registry，reason 为 null（guard 只在
    缺 helper 时触发）。
- 定向：上述新 test 1/1 通过，修改文件 format/analyze 无问题。
- LH-233 在加 guard 前已带临时真实 bashls+shellcheck 跑过原 Bash test 3s通过；
  本轮试图重新临时下载以在加 guard 后再跑真实 test 时 GitHub TLS/连接被重置
  （curl exit35/28，重试仍失败），因此不在本轮声称 post-guard 真实 External
  E2E；已清理临时下载目录。逻辑上 PATH 有 shellcheck 时 reason=null 的单测已
  覆盖，最终仍需后续网络恢复时补一次真实复跑证据。
- 后续补证：LH-235 网络恢复后重新临时获取 bashls+shellcheck 并运行原真实
  Bash test → 2s 1/1通过；guard 未阻断真实依赖路径。详见
  `lh235-bash-guard-real-validation.md`。

## 3. 成本、限制、回滚

- 成本：registry 构建时仅对带 helper 标记的 preset 做一次 PATH 查找；诊断前
  一个 nullable 检查，无额外子进程/网络/存储；不会自动修复环境。
- 限制：guard 只覆盖可信内置 Bash preset；custom `SLH_LSP_SERVERS` 覆盖的
  server 不保证 shellcheck 检查。shellcheck 不在 PATH 但 bashls 能通过其他
  配置找到时会被保守拒绝（消息给出 PATH 要求）；仅 Windows 实测。shellcheck
  实际运行后仍可能报自身警告/失败，不表示所有 Bash 诊断完整。
- 回滚：移除新字段/计算/诊断前 guard/test 文档即回 LH-233；无依赖/schema/存储
  迁移。

## 4. 验证与提交

- 定向：修改文件 `dart format`/`dart analyze` 无问题；新 missing-shellcheck
  guard test 1/1通过。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture95
  文件0违规、`flutter analyze` 无问题、format184 文件0改；domain89、contracts2、
  adapters302、UI38、app67，总计 **498** 测试；Windows Release 成功（54.4s）。
- 本地提交（未 push/tag）：`ce9f6cf` —
  `fix: fail Bash diagnostics closed when shellcheck is missing`；随后 docs 收尾提交。
