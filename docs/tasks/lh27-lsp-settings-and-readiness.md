# LH-27 编程助手长程任务卡：任意语言 LSP 的 settings 与 readiness 配置

> 状态：**已完成（2026-12-20）**。承接 LH-22–LH-26；用户在长程目标中授权自动
> 排期执行。本卡补任意 LSP server 的可信配置能力，不增加自动下载/常驻/新依赖。

## 1. 目标

1. **可信 `settings` 配置**：`SLH_LSP_SERVERS` 的 server 条目可带可选 JSON
   object `settings`；仅用于回答 `workspace/configuration`，不写入工作区/日志。
   客户端只对有 settings 的 server 声明 `workspace.configuration=true`；
   `_answerServerRequest` 对请求的每个 item 按 `section` 返回嵌套配置值（支持
   `section` 直接 key 与点分嵌套；无 section 返回完整 settings；缺失 section 返回
   null）。不改变无 settings 的旧 null 响应/Dart 行为。
2. **自定义 readiness**：server 条目可带可选布尔 `wait_for_server_status`；true 时
   对自定义 server 同样声明 `experimental.serverStatusNotification` 并在 didOpen
   后等 `experimental/serverStatus.quiescent=true`（复用内置 Rust 已验证机制）。
   内置 Rust 默认仍 true；其它默认 false。
3. **严格配置校验**：`settings` 必须为 JSON object，`wait_for_server_status` 必须
   boolean；错类型 fail-closed；仍受总 64KiB/未知字段等既有校验。
4. **证据/收尾**：fake LSP 主动发 `workspace/configuration`（嵌套 section/缺失
   section/空 item），断言返回值和 configuration log；添加非法 settings/flag
   拒绝；全量门禁、文档/ADR/route/任务卡更新，本地提交。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-27.1 | settings schema + configuration 响应 | 合法 settings 被构造进 spec、客户端声明并正确回答 sections；无 settings 行为保持 | **已完成** |
| LH-27.2 | custom wait_for_server_status | 校验 bool；自定义 server 可等待 quiescent（复用 LH-26 机制） | **已完成** |
| LH-27.3 | fake 回归与边界 | fake 配置请求三种 item 返回 expected；非法 settings/flag error；Dart/真实预设回归保持 | **已完成** |
| LH-27.4 | 收尾 | 文档/ADR/质量记录/roadmap/AGENTS/README、全量门禁、本地 commit、干净树 | **已完成** |

## 3. 明确不做

- 不读取工作区配置文件作为 server settings/command 来源；仍只信任用户进程环境。
- 不实现 `workspace/configuration` 写回、动态注册、didChangeConfiguration 自动
  推送、settings 持久化/UI 编辑、server 自动安装/下载；不增加常驻 server。
- 不改变工具 descriptions/schema/prompt 资产（R1 模型可见 token 增量为 0）。

## 4. 安全/成本/回滚

- `settings` 是用户信任环境提供的 JSON，大小受 64KiB 总配置上限限制；只用于
  LSP JSON-RPC 回包，不写入文件/日志/prompt。未知字段/类型 fail-closed。
- 无新依赖/网络/后台/权限；代码差异限于 registry/client/tests/docs。
- 回滚：revert feature commit；无 settings 的 Dart/默认 server 行为保持。

## 5. 交付结果

- **已落地**：`LanguageServerSpec.settings` + 严格 config parser（`settings` 必须
  JSON object、`wait_for_server_status` 必须 bool）；客户端仅在有 settings 时
  声明 `workspace.configuration=true`，`workspace/configuration` 对 items 的
  `section` 做精确 key/点分嵌套查找、缺失返回 null、无/空 section 返回完整
  settings、无 settings 仍全 null。`wait_for_server_status` 可让自定义 server
  复用 `experimental.serverStatusNotification` quiescent 等待（内置 Rust 默认仍
  开启）。无新依赖/工具/description/prompt（R1 模型可见成本 +0）。
- **证据**：fake LSP 新增 `request_settings` 行为：在 initialized 后发
  `workspace/configuration` id 900 请求
  `[fake.settings, fake.missing, {}]`，配置
  `settings={'fake': {'settings': {'mode':'strict','level':2}}, 'other': true}`
  的实际回包为 `[{'mode':'strict','level':2}, null, 完整 settings]` 并写入 config
  log；原 14 次 didOpen/初始化 options/diagnostics/actions/format/rename 断言
  保持。配置拒绝测试新增数组 settings、字符串 wait flag 两类错误。无新测试
  函数（仍 220）。
- **全量门禁**：220 测试通过（domain 38、contracts 2、adapters 136、UI 26、
  app 18）、格式 117 文件 0 待改、架构 61 文件 0 违规、`flutter analyze` 无问题、
  `flutter build windows` Release 成功；真实 server env 设置时预设测试执行；
  无模型调用（0 tokens）、无新 pub 依赖/许可变化。
- **未验证/限制**：不实现 settings 自动推送/didChangeConfiguration/动态注册/
  UI 编辑/工作区文件配置来源；`wait_for_server_status` 依赖 server 真正发
  experimental/serverStatus（不发则 timeout）；payload 仅 JSON 类型校验，
  server-specific 语义由用户/服务端负责；其他平台未测。
- **回滚**：revert feature commit；无 settings 的旧 server/Dart 行为保持。详见
  quality §4.54。
- **本地提交（未 push/tag）**：`3236dc5` — `feat: add trusted LSP settings and
  readiness configuration`；本卡收尾文档另见随后 `docs: close LH-27 ...` 提交。
