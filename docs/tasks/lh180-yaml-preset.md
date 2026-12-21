# LH-180 编程助手长程任务卡：YAML yaml-language-server 内置预设与可用性夹具收口

> 状态：**已完成（2026-12-21）**。在暂停记录 `lh180-yaml-preset-deferred.md`
> 后恢复：保留真实 YAML 预设，并把原先把 `.yaml` 当“未知扩展”的测试改为
> `.unknown` 夹具；不删除/弱化任何错误路径断言。

## 1. 生产

- registry 新增 `yaml` preset：`.yaml/.yml → yaml`，
  `yaml-language-server --stdio`，环境覆盖 `SLH_YAML_LANGUAGE_SERVER_PATH`；
  缺外部可执行时不注入/不下载/不联网；无新仓库依赖、工具、schema、prompt。

## 2. 既有契约适配

- `code_hover_test`、`code_symbols_test`、`code_format_test`、
  `code_completion_rename_test`、`code_navigation_test` 的“未配置 server”反例：
  - fixture 增加 `notes.unknown`（纯文本）；
  - 参数从 `pubspec.yaml` 改为 `notes.unknown`；
  - 断言仍精确要求 `No language server is configured for ".unknown" files`；
  - 没有删测试、没有跳过或放宽预期。
- 真实 web preset test 扩展 YAML：`config.yaml` 含 name/count/items；
  断言 `YAML symbol outline`、`Array items`、真实 file sha256、YAML 诊断头、
  `No diagnostics matched.`、paths；原 JSON/CSS/HTML 断言保持。

## 3. 验证

- temp 安装 `yaml-language-server@2.0.0` 仅在系统 temp，非 repo 依赖；
  env 指向 temp `.cmd`；定向真实测试 passed，非 skip。
- 完整门（挂载 temp JSON/CSS/HTML/YAML 与 C# 真实 server）结果记录在
  quality §4.248；无新增 test 函数，计数仍 **374**；format151/arch80。

## 4. 风险/回滚/限制

- 只验证 symbols＋零诊断正常 session；未验证错误 schema、联网下载 schema、
  hover/completion、编辑、其它版本/平台/真实项目/模型；
- 外部 server 缺失时 YAML 工具按原有不可用错误路径；不宣称所有语言完备；
- 回滚移除 preset、测试 YAML 条目、五处 `.unknown` 夹具改动及文档，恢复 LH-178。

## 5. 本地提交

- 生产/测试/文档提交（未 push/tag）：`<LH180_FEAT_HASH>` —
  `feat: add YAML language server preset with availability fixture update`；
  随后 docs 收尾提交。
