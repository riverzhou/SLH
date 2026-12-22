# ADR 0015：v1 简单插件系统边界（用户授权 2026-12-22）

## 决策

用户要求把“能用的插件系统”纳入 1.0，并追加 MCP 能力。v1 聚焦三类，按价值/风险排序：

1. **工作流 Skill / Prompt Pack**（先交付）：本地 `slh.skill.v1` JSON，保存 name/
   description/prompt；输入区“插件”菜单选中后把 prompt **可见地插入输入框**，
   用户可编辑再发送。不执行代码、不自动发送、不隐藏注入 system。
2. **本地 stdio MCP 工具服务插件**（用户追加，替代原“自研命令工具插件”；LH-295
   已实现MVP，真实Chrome Browser MCP tab list跑通）：
   计划支持 initialize / tools list / tools call；本地可信 server、默认关闭；
   每次工具调用逐次用户审批；无 shell、有界超时/输出；不做远程 OAuth/市场/
   常驻 daemon；MCP resources/prompts/远程HTTP/OAuth 不在范围。
3. **项目验证检查插件**：声明式项目检查命令，复用有界执行与审批边界；触发由
   显式操作/工具调用，不在后台自动跑。LH-296 已实现 MVP：固定 argv 无参数
   `verify_<id>` 工具、逐调用审批、有界超时/输出与退出码返回。

## 边界

- 不把声明型 prompt 片段（旧 C6）/ Skill/Prompt 包冒充可执行工具插件。
- MCP/验证命令不是系统级沙箱：本地进程以当前用户权限运行，只安装可信本地配置；
  不自动下载安装、不提供网络插件市场、不做隐式后台执行。
- 插件文件位于 `%LOCALAPPDATA%\slh_app\plugins\skills`（仅 Skill 首片已接）；
  不写密钥；加载文件限制数量/字节/长度，坏文件忽略并诊断，不回显原文。
- 所有插件 UI 必须显示真实来源/状态，不让模型安装/启用插件；临时执行默认无。

## 验收

- Skill 首片：严格 loader 单元测试 + widget 菜单/插入不发送测试 + 真实 Windows app
  菜单出现并插入 prompt 到输入框（截图/树证据），无模型请求。
- MCP/验证后续各需协议/审批/取消/超时/输出边界测试与实际冒烟，完成后才能宣称
  三类插件 1.0 收尾。
