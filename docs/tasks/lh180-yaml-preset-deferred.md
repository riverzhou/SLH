# LH-180 调查记录：YAML 预设会改变既有可用性契约，整合暂缓

> 后续（Round 209 恢复）：已在 [lh180-yaml-preset.md](lh180-yaml-preset.md) 完成
> `.unknown` 夹具收口并启用 YAML 预设；本文件保留暂停时的历史记录。

> 状态：**部分调查完成，代码回滚，未启用 YAML 内置**。用户要求本轮后暂停。

## 尝试

- `vscode-langservers-extracted` 已包含 `yaml-language-server@2.0.0` 另装 temp；
  真实 `code_symbols` 对 config.yaml 返回 YAML outline/String name/Number count/
  Array items；diagnostics正常空 session。能力本身可运行。
- 尝试在 registry 增加 yaml preset（`.yaml/.yml`, `yaml-language-server --stdio`,
  `SLH_YAML_LANGUAGE_SERVER_PATH`），扩展真实 web preset test，更新文档。

## 发现的问题

- 部分既有测试用 `pubspec.yaml` 作为“未配置语言服务器”的反例（code_hover/
  code_symbols/code_format/code_completion_rename/code_navigation），在挂载
  YAML server 后 `.yaml` 变为可用，原期望错误不再成立，完整门因此失败。
- 这不是 YAML server 质量问题，而是新增语言改变既有工具可用性夹具/契约：
  必须同步审计这些测试与文档，不应临时弱化断言或仅删除失败测试。
- 本轮时间到，且用户要求暂停，故将 registry/test/文档所有 YAML试验用
  `git restore` 恢复；删除临时 taskcard。当前树等同已绿色 HEAD `2baed9b`。

## 暂停状态

- 无生产/测试/依赖变更；外部 `yaml-language-server@2.0.0` 仅留在系统temp
  `slh-ls-tools-yaml`，不影响默认环境/可人工删除。
- 最近确认绿色仍 LH-178：374 tests/format151/arch80/Windows Release成功。
- 后续恢复时先列明受影响的可用性 tests、区分真正应可用扩展与“unknown extension”
  夹具（如改用 `.toml`），完成全量验证再提交 YAML preset。
