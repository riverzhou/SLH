# LH-248 编程助手长程任务卡：working_set 结构化 red_list

> 状态：**已完成（2026-12-21）**。恢复后的 A 优先级（C5 结构化长期记忆）：
> 既有 working_set 已有 goal/decisions/next_steps/files/constraints，本轮按
> roadmap 补上专门的 `red_list`（已确认应避免的死路/危险做法），沿用所有
> 现有限制、持久化与动态上下文，不增加权限/依赖/存储。

## 1. 目标与实现

- `workspace_read_only_tools.dart` working_set 工具描述/schema：新增
  `red_list` 数组字符串（tool description 标明 known dead ends/approaches to
  avoid）；set 的 listKeys、错误提示、empty state、read state 兼容字段与
  workingSetDynamicContext.hasLists 全部纳入 red_list。
- `red_list` 复用现有校验：max 20 items、每项≤1000 chars、非字符串拒绝、
  trim/丢弃空项、整状态≤16000 chars；set 仍保留未提供字段并替换提供字段，
  clear 清空；旧状态文件缺 red_list 时默认空列表（无迁移）。动态上下文仍为
  same working-set JSON 作为 untrusted session-maintained notes 注入，长度
  仍由 maxChars clamp(500..8000) 及 UTF-16 截断保护；不新增 token/prompt/权限。

## 2. 测试

- 延伸 `workspace_read_only_tools_test.dart` 两个既有 test（无新增测试数）：
  - persistence test 的 set 加 red_list `Do not regex-match untrusted input`，
    fresh tool get 后仍见该内容；追加 red_list 为字符串的非法输入 isError=true。
  - dynamic context test set 加 `Avoid speculative broad refactors`，断言注入
    context 含 `"red_list":["Avoid speculative broad refactors"]`，其余 bounded/
    stale/new goal/clear 回归继续。
- 定向两个既有 test 各1/1通过；format/analyze无问题；无新增测试计数（仍
  domain89/contracts2/adapters303/UI38/app69=501）；format184/arch95不变。

## 3. 限制、验证与提交

- 仅 working_set 结构化字段扩展，不是完整长期记忆体系/向量库/跨工作区同步；
  red_list 仍是模型/会话维护的不可信本地 notes，可能 stale，不替代验证；仅
  Windows 实测。
- 回滚：移除 red_list schema/状态字段/keys/测试/文档即回 LH-247（工作集存量
  文件无 schemaVersion，旧字段数据可继续读取；无迁移）。

## 4. 验证与提交

- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture95
  文件0违规、`flutter analyze` 无问题、format184 文件0改；domain89、contracts2、
  adapters303、UI38、app69，总计 **501** 测试；Windows Release 成功（52.0s）。
- 本地提交（未 push/tag）：`3b2aaf1` —
  `feat: add red_list to structured working set notes`；随后 docs 收尾提交。
