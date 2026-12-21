# LH-228 编程助手长程任务卡：slh_chat / slh_trace --version

> 状态：**已完成（2026-12-21）**。两个本地 CLI 新增 `--version`，在读取
> 资产/密钥或联网前打印共享版本常量并退出0；新测试确保常量与 app pubspec
> version 同步，且调用不需要任何 profile/key/网络。

## 1. 目标与设计

- 新 `apps/slh_app/lib/src/cli_version.dart`：`const String slhCliVersion =
  '0.1.0+1'`（纯常量，不读文件/环境）；自动化测试读取 `apps/slh_app/pubspec.yaml`
  的 `version:` 校验严格相等，防止人工漂移。
- `apps/slh_app/bin/slh_chat.dart`：`_Options` 新增 `version` bool 并识别
  `--version`；usage 加入说明；`_run` 在 help 后、`--list-profiles`/profile
  资产读取/选择/预算/gateway 前短路，stdout `slh_chat <version>`、退出0。
  与 `--help` 同时出现时 help 优先（现有分支顺序）；`--version` 与
  `--prompt-assets missing`/缺失 `SLH_MODEL_PROFILES`/未知 `SLH_PROFILE`/fake
  key/unreachable base URL 同用时仍退出0、stderr空。
- `apps/slh_app/lib/src/trace_replay_cli.dart`：usage 增 `slh_trace --version`
  与选项说明；`runTraceReplayCli(['--version'])` 在读取文件/参数路径校验前
  stdout `slh_trace <version>` 退出0；其他 summary-only/help/路径/错误行为不变。
- 无新依赖/权限/存储/schema/prompt；不查询网络/更新源/密钥；不写入任何文件。

## 2. 测试与证据

- 新 `apps/slh_app/test/cli_version_test.dart` 3 tests（app62→**65**、总490→**493**）：
  1) 读 app pubspec 的 version 行并断言等于 `slhCliVersion`；
  2) `runTraceReplayCli(['--version'])` 退出0、out 精确 `slh_trace 0.1.0+1\n`、
     err空，不提供 trace 路径；
  3) Flutter test 内真实 bundled dart 子进程运行 `slh_chat --version
     --prompt-assets missing-version-assets.json`，同时设置缺失的
     SLH_MODEL_PROFILES/SLH_PROMPT_ASSETS、未知 SLH_PROFILE、localhost:1
     endpoint 与 fake key；退出0、stdout 精确 `slh_chat 0.1.0+1\n`、stderr空
     （没有资产/key/网络访问）。
- 定向：`dart analyze` 无问题、新 version tests 3/3、既有 trace_replay_cli
  5/5 通过。format 184 文件0改、architecture 95 文件0违规（新 lib 文件 +1）。

## 3. 成本、限制、回滚

- 成本：常量/两个布尔 flag/打印一行；无 I/O/网络增量；无新依赖/后台/工具/
  权限/存储。
- 限制：版本号跟随 pubspec 手工维护，测试只在本仓库测试时校验，不嵌入构建
  日期/commit/平台；`slh_trace --version` 只接受单独参数；`slh_chat` 与
  `--help` 同用显示帮助；仅 Windows 实测。
- 回滚：移除常量/两个 flag/usage/测试/文档即回 LH-227；无依赖/schema/存储迁移。

## 4. 验证与提交

- 定向：修改文件 `dart format`/`dart analyze` 无问题；新 version tests 3/3、
  既有 trace_replay_cli 5/5 通过。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture95
  文件0违规、`flutter analyze` 无问题、format184 文件0改；domain88、contracts2、
  adapters300、UI38、app65，总计 **493** 测试；Windows Release 成功（4.8s）。
- 本地提交（未 push/tag）：`4f755ee` —
  `feat: expose shared CLI version flag`；随后 docs 收尾提交。
