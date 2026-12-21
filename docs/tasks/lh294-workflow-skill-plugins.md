# LH-294 编程助手长程任务卡：工作流 Skill/Prompt 插件首片

> 状态：**Skill 插件首片完成并做真实桌面插入验证**（2026-12-22）；MCP stdio
> 工具插件与项目验证检查插件仍待实现（见 ADR 0015）。

## 1. 实现

- `packages/slh_ui/lib/src/plugins/prompt_plugins.dart`：PromptPlugin/
  PromptPluginCatalog/provider（UI只读，默认空）。
- `apps/slh_app/lib/src/prompt_plugin_loader.dart`：从
  `%LOCALAPPDATA%\slh_app\plugins\skills\*.json` non-recursive严格加载
  `slh.skill.v1`（仅schema/id/name/description/prompt字段；id slug；name≤80/
  desc≤200/prompt≤6000；单文件≤64KiB、≤32文件；坏/重复/超限忽略并诊断，不回显
  原文）；main仅在持久化启动时加载并override provider。
- `conversation_pane.dart`：输入区插件菜单；item显示名称/描述/技能目录；选择仅
  调用 `_insertPromptPlugin` 将 prompt可见写入输入框（已有用户文字放在后面），
  焦点回输入框；不发送请求。插件按钮显示真实数量；空目录提示。
- 用户新要求 MCP → 设计三件套调整为：Skill包、本地stdio MCP工具服务、
  项目验证检查（原自研命令工具被MCP替代）。ADR0015记录；MCP尚未实现。

## 2. 验证

- loader tests 2：有效文件按路径排序加载/坏schema/未知字段/重复id/超大文件跳过且
  错误不含原文；missing/oversize fail-closed。
- widget既有测试扩展：菜单选“代码审查”后 `composer-input` 可见该prompt，
  gateway prompts仍为空（不自动发送）。
- 真实Windows/CUA：重建后按钮“插件 1. 工作流插件”；打开菜单显示“只读代码审查”
  及技能目录；UIA选中后输入框里出现完整只读代码审查prompt、发送按钮启用、
  焦点回输入框；未自动请求。示例文件只在AppData，不入库。
- 全量门ALL_PASS：architecture112文件0违规、analyze无问题、format216文件0改、
  domain95/contracts2/adapters310/UI53/app83=**543**测试、Windows Release
  45.5s成功。未弱化断言/无新依赖。

## 3. 后续队列

1. **MCP stdio 插件**：本地可信配置文件、默认关闭；initialize/tools list/call；
   逐调用审批、无shell、超时/输出有界、失败清理；不做远程OAuth/市场/常驻；
   先设计协议/启动/取消/错误与测试，再接工具注入。
2. **项目验证检查插件**：声明式检查命令，复用有界执行/审批，显式触发不后台跑。
3. 两类完成后再更新 v1 插件验收/README/roadmap并做全量门+真实桌面验收。

## 4. 提交

- 首片提交（未 push/tag）：`a4341a0` —
  `feat: add local workflow skill prompt plugins`；随后 docs 收尾提交。
