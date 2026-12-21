# LH-231 编程助手长程任务卡：slh_chat --list-profiles --json

> 状态：**已完成（2026-12-21）**。`--list-profiles` 增加仅限该命令的 `--json`
> 机器可读输出：固定 schema、按 id 排序、与文本列表相同的单行化/限长/公开字段
> 省略规则；不需要模型/密钥/网络，坏资产与单独 `--json` 均受控退出64。

## 1. 目标与设计

- `apps/slh_app/lib/src/cli_profile_assets.dart` 新
  `renderCliModelProfileListJson(ModelProfileRegistry)`（`dart:convert` 标准库，无
  新依赖）：单行 JSON+`\n`；顶层
  `{"schema":"slh.cli.model_profiles.v1","profiles":[...]}`；按 id 排序的 profiles
  每项固定键 `id`/`display_name`/`gateway`/`model`/`prompt_profile`/`images`
  （bool）。复用 `_cliProfileField` 去掉 ASCII 控制字符/折叠空白/trim/长度限制
  （id96/display/model160/gateway32/prompt96，超长`…`）。不输出 baseUrlEnv/
  credentialEnv/密钥/endpoint 实际值；不读取 API key/不请求网络。
- `apps/slh_app/bin/slh_chat.dart`：usage 增 `--json` 说明；`_Options` 新增
  `jsonOutput` bool；解析 `--json`；若非 `--help` 且没有 `--list-profiles`，
  抛 `--json 仅可与 --list-profiles 一起使用。` → `_run` 选项解析错误退64、
  stdout空/stderr帮助。`--list-profiles` 分支有 `--json` 时输出 JSON；文本模式
  不变；`--profile`/`--version`/`--help` 既有优先级/短路保持。
- 无新依赖/权限/存储/协议/schema 迁移/prompt；未改 profile 资产读取/安全边界。

## 2. 测试与证据

- 扩展既有 `profile list is sorted, single-line and omits credential fields`：
  `renderCliModelProfileListJson(registry)` 为单行+结尾换行，不含测试 endpoint/
  credential env 名称；decode 后 schema `slh.cli.model_profiles.v1`、profiles2、
  alpha 在前且字段严格相等（id/display_name/gateway/model/prompt_profile/
  images true）；zeta display_name `Zeta Injected` 扁平化、images false、长 model
  裁剪带`…`且长度<300。
- 新 app test（`cli_profile_assets_test.dart`）：
  real bundled dart subprocess `slh_chat --list-profiles --json`，环境为未知
  SLH_PROFILE、localhost:1 base URL 覆盖、fake API key；exit0、stdout单行 JSON
  结尾换行、无 fake key/endpoint env 名；decode schema/2 profiles 按 id 排
  `cloud-deepseek-v4.1-flash`、`local-qwen4-35b-a3b-strata`，local
  images=true/gateway=openai/prompt_profile=cloud_strong.v1；另 bare `--json`
  exit64/stdout空/stderr含 `--json 仅可与 --list-profiles 一起使用。`且不含
  fake key。app66→**67**、总496→**497**；format184/arch95 不变。

## 3. 成本、限制、回滚

- 成本：仅 `--list-profiles` 时序列化少量公开 profile 字段；无额外 I/O/网络/
  依赖/后台；未 list 时仅多一次 flag 解析/64错误。
- 限制：JSON 固定 schema（非通用 profile 配置导出/无 endpoint/budget/thinking/
  策略字段）；不匹配 --list-profiles 的 --json 报错（--help 仍显示帮助）；仅
  Windows 实测。
- 回滚：移除 JSON renderer/flag/usage/测试/文档即回 LH-230；无依赖/schema/存储
  迁移。

## 4. 验证与提交

- 定向：修改文件 `dart format`/`dart analyze` 无问题；`cli_profile_assets_test.dart`
  全部5/5通过（含新增真实 JSON CLI 子进程 test）。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture95
  文件0违规、`flutter analyze` 无问题、format184 文件0改；domain89、contracts2、
  adapters301、UI38、app67，总计 **497** 测试；Windows Release 成功（4.5s）。
- 本地提交（未 push/tag）：`9fc67f6` —
  `feat: add JSON output for CLI profile listing`；随后 docs 收尾提交。
