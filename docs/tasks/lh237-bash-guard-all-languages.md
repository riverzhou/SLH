# LH-237 编程助手长程任务卡：Bash guard 的 all_languages 路径回归

> 状态：**已完成（2026-12-21）**。仅扩展已存在的缺失-shellcheck guard 测试：
> 同一 dummy Bash server 经 `code_diagnostics(all_languages:true)` 分组路径
> 也必须 fail-closed，确认多语言聚合不能绕过依赖保护。无生产代码改动。

## 1. 目标与结果

- LH-234 的 `diagnosticsUnavailableReason` guard 位于 `_codeDiagnosticsLsp`；
  单 server 的缺失 shellcheck 测试已覆盖。`_codeDiagnosticsAllLanguages` 经
  server 分组后也调用 `_codeDiagnosticsLsp`，并对其 isError 立即返回，但此前
  没有专门断言该路径。
- 在既有 `Bash diagnostics fail closed with an actionable error when shellcheck
  is absent` 测试中增加 `code_diagnostics(paths:['sample.sh'],
  all_languages:true)`：同样 dummy bash-language-server.exe、PATH 无 shellcheck，
  断言 `isError=true`、文本含 `Bash/Shell diagnostics require shellcheck on PATH.`、
  不含 `No diagnostics matched.`。无需/未改生产代码；错误不经聚合分支吞掉。
- 定向：format/analyze test 文件无问题；该 guard test 1/1通过；无新增测试数
  （仍498/adapters302/domain89/UI38/app67），format184/arch95 不变；无依赖/
  权限/存储/prompt。

## 2. 限制、验证与提交

- 该回归仍只覆盖可信内置 Bash preset 的缺 helper 场景；custom server 与依赖
  存在实际运行见 LH-233/234/235记录；未检查多个语言混合时其他分组行为（guard
  错误先返回，不宣称继续分析其他组）。仅 Windows。
- 回滚：移除新增所有语言断言/本卡即回 LH-236；无生产/依赖/存储迁移。

## 3. 验证与提交

- 定向 guard test 1/1通过；`dart format`/`dart analyze` 无问题。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture95
  文件0违规、`flutter analyze` 无问题、format184 文件0改；domain89、contracts2、
  adapters302、UI38、app67，总计 **498** 测试；Windows Release 成功（4.8s）。
- 本地提交（未 push/tag）：`d2a611b` —
  `test: cover Bash guard through all-languages diagnostics`；随后 docs 收尾提交。
