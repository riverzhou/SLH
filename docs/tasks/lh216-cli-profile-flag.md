# LH-216 编程助手长程任务卡：CLI 显式 `--profile <id>` flag

> 状态：**已完成（2026-12-21）**。此前 CLI 只能在 shell 设置 `SLH_PROFILE` 选
> profile；本轮增加显式 `--profile <id>`（也支持 `--profile=<id>`），flag 优先于
> env，复用同一 profile 资产加载/全部解析/未知/缺失 fail-closed 路径。

## 1. 目标与范围

- `cli_context_compactor.dart` 新 `cliEffectiveProfileId(explicitFlag,
  environmentValue)`：显式 flag 非 null 时 trim 后必须非空（空抛
  `FormatException('--profile 不能为空。')`），且优先于 env；env 仅在 flag 为 null
  时 trim 后非空使用，否则 null（legacy 无 profile 行为不变）。
- `slh_chat.dart`：`_Options` 增 `profile` 字段与 `--profile` value 解析（调用同一
  helper）；`_run` 的 profile 选择改为 `cliEffectiveProfileId(options.profile,
  _env('SLH_PROFILE'))`，其余加载/校验/覆盖/strategy/trace 使用原路径；未知 id
  错误改为 `Model profile "<id>" is not registered.`（仍 `profile 配置错误` 退64）。
  `--help` 增 `--profile <id>` 与环境优先级。无新 flag 名称冲突/依赖/prompt/
  权限/存储/schema。
- 非目标：不新增 profile/模型/provider；不读 UI settings/DPAPI；不改变无 flag
  无 env 的 legacy CLI；不改变显式 `--provider/--model/...` 覆盖 profile 的规则。

## 2. 测试与真实证据

- `cli_context_compactor_test.dart` 10→11：flag `' cloud-... '` 胜 env local；
  flag null 时 env trim 后返回；null/空白 env 返回 null；显式空白 flag 抛
  FormatException 含 `--profile 不能为空`。app58→59，总474→**475**；
  format180/arch92 不变。
- 真实 loopback CLI（清理 profile/profile key 等 legacy env，`SLH_BASE_URL=
  127.0.0.1:<port>/v1`；mock OpenAI Responses SSE）三次请求：
  1) env=local + `--profile cloud-deepseek-v4.1-flash` → 请求 model
     `deepseek-v4.1-flash`（flag 胜 env）；
  2) env=cloud + `--profile local-qwen4-35b-a3b-strata` → model
     `qwen4-35b-a3b-ud-iq4_xs`；
  3) 无 flag + env=cloud → model `deepseek-v4.1-flash`（env 回退保留）。
  另 `--profile does-not-exist` 退64、stdout空、stderr `profile 配置错误: Model
  profile "does-not-exist" is not registered.`；`--profile=` 退64、stderr含
  `--profile 不能为空。` + usage；两次非法均未增加 server 请求数。

## 3. 成本、限制、回滚

- 成本/限制：仅 CLI 参数解析/文档；profile id 会出现在受控错误（非 secret），
  未知/空值不启动 gateway；flag 为 shell 参数，未改 UI/密钥库/其他 env；真实
  probe 用 loopback mock，不是模型质量/跨平台证据；仅 Windows 实测。
- 回滚：移除 helper/`_Options.profile`/解析与接线/help/测试即可回 LH-215；无
  schema/存储/依赖迁移。

## 4. 验证与提交

- 定向：`cli_context_compactor_test.dart` 11/11 通过；修改文件 `dart analyze`
  无问题；真实 loopback flag 双向选择/env回退/未知/空值探针见 §2。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture92
  文件0违规、`flutter analyze` 无问题、format180 文件0改；domain87、contracts2、
  adapters289、UI38、app59，总计 **475** 测试；Windows Release 成功（6.1s）。
- 本地提交（未 push/tag）：`6c8c827` —
  `feat: add explicit CLI --profile selector`；随后 docs 收尾提交。
