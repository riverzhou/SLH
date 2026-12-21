# LH-241 编程助手长程任务卡：slh_chat --model-profiles 显式执行资产路径

> 状态：**已完成（2026-12-21）**。`slh_chat` 新增 `--model-profiles <path>`，
> 其优先级高于 `SLH_MODEL_PROFILES`，并同时用于 `--list-profiles` 与正常
> profile 选择；prompt 资产解析/默认规则/错误退出码保持。无新依赖/权限/存储。

## 1. 目标与设计

- `apps/slh_app/bin/slh_chat.dart`：`_Options` 新 `modelProfilesPath`；usage
  增 `--model-profiles <path>`（优先于 SLH_MODEL_PROFILES；默认 prompt 资产旁），
  `--list-profiles` 说明改为用 `--prompt-assets`/`--model-profiles`（或 env）
  定位资产。parser 取参数并 trim；空值抛 `--model-profiles 不能为空。`。
- 两个 profile registry 解析点改为
  `explicitPath: options.modelProfilesPath ?? _env('SLH_MODEL_PROFILES')`：
  1) `--list-profiles` 分支（文本/JSON/help 行为不变）；2) 正常 profile 选择分支
  （随后仍校验 profile/prompt/endpoint等 fail-closed）。显式 flag 优先于 env；
  未传 flag 时沿用 env/资产旁默认。不改变 `--prompt-assets` 语义与 resolver。
- 无新依赖/协议/权限/存储/prompt/schema；密钥仍不读取/不输出。

## 2. 测试与证据

- `apps/slh_app/test/cli_profile_assets_test.dart` 新1 test（app67→**68**、
  总498→**499**）：
  1) 真实 bundled dart 子进程 `--list-profiles --model-profiles
     assets/model_profiles.json`，同时设置 `SLH_MODEL_PROFILES=missing-env...`
     与 fake key：退出0、stdout profiles2、stderr空、无fake key（显式flag覆盖env）。
  2) `--model-profiles missing-explicit-model-profiles.json --list-profiles`，
     同时 `SLH_MODEL_PROFILES=assets/model_profiles.json` 与fake key：退出64、
     stdout空、stderr `profile 配置错误:` + `Model profile registry file does not
     exist.`、无fake key（显式路径缺失仍fail-closed）。
- 定向该 test文件6/6通过；dart format/analyze无问题。format184/arch95不变。

## 3. 限制、成本、回滚

- 成本：一个可选路径 flag/trim；不新增I/O（替换原解析路径），无新依赖/网络。
- 限制：仅模型 profile 资产路径，不是任意 workspace 注入接口（路径由CLI用户
  显式参数/受信env提供）；仍不做环境变量展开/目录选择；只覆盖 list-profiles
  与正常 profile 选择两条路径，未新增完整配置导出；仅Windows实测。
- 回滚：移除 flag/字段/两处explicitPath接线/测试/文档即回 LH-240；无迁移。

## 4. 验证与提交

- 定向：修改文件 `dart format`/`dart analyze` 无问题；`cli_profile_assets_test.dart`
  全部6/6通过。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture95
  文件0违规、`flutter analyze` 无问题、format184 文件0改；domain89、contracts2、
  adapters302、UI38、app68，总计 **499** 测试；Windows Release 成功（4.3s）。
- 本地提交（未 push/tag）：`426ef7f` —
  `feat: add explicit model-profiles CLI asset path`；随后 docs 收尾提交。
