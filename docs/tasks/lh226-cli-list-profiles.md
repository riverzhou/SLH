# LH-226 编程助手长程任务卡：slh_chat --list-profiles 只读 profile 目录

> 状态：**已完成（2026-12-21）**。CLI 新增 `--list-profiles`：读取既有
> prompt/model profile 资产并列出公开元数据后退出0；不请求模型/网络、不读取
> API key；配置错误沿用 `profile 配置错误` 退64。无新依赖/权限/存储/工具。

## 1. 目标与设计

- `apps/slh_app/bin/slh_chat.dart` `_Options` 新增布尔 `--list-profiles`；
  `_run` 在 `--help` 之后、`cliEffectiveProfileId`/provider/budget/图片/gateway
  之前短路。用 `resolveCliPromptRegistryFile(options.promptAssetPath ??
  _env('SLH_PROMPT_ASSETS'))` 与 `resolveCliModelProfilesFile(promptRegistryFile,
  explicitPath: _env('SLH_MODEL_PROFILES'))` 读 profile registry；失败
  FileSystemException/FormatException → stderr `profile 配置错误: ...`、64。
  `--list-profiles` 不要求 `--model`/key/endpoint，也不受 `SLH_PROFILE` 选择影响。
- `cli_profile_assets.dart` 新增 `renderCliModelProfileList(ModelProfileRegistry)`：
  header 明示 read-only/no model request/credential lookup/network；按 id 排序；
  每行 `- id: displayName | gateway=... | model=... | prompt=... | images=yes|no`；
  footer `profiles: N`。所有字段去除 ASCII 控制字符/折叠空白/trim，限制
  id≤96/display/model≤160/gateway≤32/prompt≤96（超长带 `…`，不拆 surrogate）；
  **不输出** baseUrlEnv/credentialEnv/密钥/endpoint 实际值。
- 帮助文本列出 flag 并说明无需 API key/模型请求；无颜色/JSON/当前选择标记。

## 2. 测试与证据

- `cli_profile_assets_test.dart` 新增2 tests（app59→61、总486→**488**）：
  1) renderer：构造 registry 顺序 zeta→alpha，zeta displayName `Zeta\nInjected`、
     model 200字符、images=no；alpha images=yes。断言 4 行、alpha 在前、
     zeta 换行被扁平化为空格、长字段裁剪、footer `profiles: 2`，输出不含
     测试 endpoint/credential 环境变量名（PUBLIC_ENDPOINT_ENV_DO_NOT_PRINT、
     SECRET_CREDENTIAL_ENV_DO_NOT_PRINT）。
  2) real subprocess（Flutter test 内用 FLUTTER_ROOT 旁的 bundled dart）：
     `dart run bin/slh_chat.dart --list-profiles` 带 `SLH_PROFILE=definitely-
     unknown-profile`、unreachable `SLH_CLOUD_BASE_URL`/`SLH_STRATA_BASE_URL`
     localhost:1、fake `SLH_API_KEY`；退出0，stdout 含两真实 profile 的 id/
     display prefix、images no/yes、`profiles: 2`，stdout/stderr 不含 fake key
     或 endpoint env 名称；`--prompt-assets missing-profile-assets.json` 时
     exit64、stdout空、stderr 含 `profile 配置错误:` 且不含 fake key。
- harness 过程：Flutter test 环境 PATH 无 `dart` → 改为从 resolvedExecutable
  推导 flutter cache dart-sdk 路径；Windows Process.run 默认 stderr 编码导致
  `profile 配置错误` 被解码为乱码 → 指定 stdoutEncoding/stderrEncoding=utf8。
  均为测试 harness 问题，产品输出/行为无变化。
- 手工 CLI 同一命令（Windows，默认资产）退出0并显示 2 个真实 profiles。

## 3. 成本、限制、回滚

- 成本：只增加布尔选项与短线列表输出；不 contact model/gateway；无新依赖/
  prompt/schema/权限/存储/工具/后台。
- 限制：只列公开字段（不含 context/budget/策略/endpoint 变量名）；无 JSON/
  彩色输出；配置缺失/畸形 fail-closed 64；显式未知 flag 仍按 parser 拒绝；
  `--list-profiles` 忽略 SLH_PROFILE/env provider 选择但不是安全边界；仅
  Windows 实测。
- 回滚：移除 renderer/flag/usage 接线/测试/文档即回 LH-225；无迁移。

## 4. 验证与提交

- 定向：修改文件 `dart format`/`dart analyze` 无问题；renderer + real
  subprocess 共4/4通过；手工 `--list-profiles` 退出0显示真实2 profiles。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture94
  文件0违规、`flutter analyze` 无问题、format182 文件0改；domain87、contracts2、
  adapters300、UI38、app61，总计 **488** 测试；Windows Release 成功（6.5s）。
- 本地提交（未 push/tag）：`a716fe8` —
  `feat: list registered CLI model profiles read-only`；随后 docs 收尾提交。
