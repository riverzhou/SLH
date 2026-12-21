# LH-253 编程助手长程任务卡：C6 只读能力清单目录审计

> 状态：**已完成（2026-12-21）**。用户授权 ABC 自主决定；完成 A 首切片、B 的
> 只读 trace 查看器后开始 C。现有 ADR0012 仍 Proposed，安装/启用/执行插件
> 仍需新 ADR 与权限确认；本轮只做受同一 `capabilityManifestRead` 门控的**只读
> 显式多 manifest 目录审计**，不执行/安装/启用任何插件。

## 1. 目标与实现

- `workspace_read_only_tools.dart`：同 gate（app/CLI 显式 env + edit/observe）
  新只读工具 `capability_manifest_catalog`（无 gate 时零工具/无 schema），
  input `paths` 显式数组 1..8 个 workspace 内 manifest JSON 路径
  （schema minItems1/maxItems8, additionalProperties:false）。
- 实现 `auditCapabilityManifestCatalog`：校验收到的 paths 全部为非空字符串；
  每个路径经 `_canonicalExisting` workspace containment/realpath，文件≤64KiB
  strict UTF-8 + LH-186 `decodeCapabilityManifestJson`（重复键/unknown fields/
  边界）；重复 canonical manifest 文件拒绝；任一无效则整调用 isError；
  按相对路径排序输出 `manifests: N` 与每份声明既有摘要信息（id/version/kind/
  scopes/permissions/budget/prompt fragment 计数+declared tokens/evidence chars/
  limitations count/sha256），明确 NOT installed/enabled/executed、default
  enabled false，不返回 prompt/evidence/limitation raw 文本。
- 抽取内部 `_manifestAuditDetail` 共用单文件与目录的输出格式，原有单文件
  `capability_manifest_audit` 行为/文案保持不变；无依赖/权限/存储/prompt注入/
  执行、无新后台/扫描目录；只读显式路径、不落盘。

## 2. 测试与限制

- 扩展现有 `capability_manifest_audit_tool_test.dart`：默认 gate 测试加
  `capability_manifest_catalog` 不在只读/edit set；新 +1 test（adapters303→
  **304**、总508→**509**）用 alpha/beta 两份有效 manifest（不同 id）经目录
  工具倒序输入，断言输出 manifests2、排序 alpha<beta、两个 sha256、id/kind、
  NOT installed/enabled/executed、不含 raw prompt/evidence/limitation sentinels、
  源文件 hash 不变、无 install_plugin 工具；拒绝重复 path、空数组、9 项、
  非数组。
- 定向该 test 文件5/5通过；format/analyze无问题；无新依赖/权限/存储/prompt/
  schema迁移；无 UI/自动发现/安装/启用/执行；只支持显式路径列表，不支持目录
  递归/glob/签名验证/市场；仍只证明 schema/manifest 形状，不证明可信或可运行；
  仅 Windows。

## 3. 回滚与验证

- 回滚：移除 catalog schema/实现/共用 helper 合并改动（可保留单文件原输出）/
  测试/文档/ADR 追加即回 LH-252；无依赖/schema/存储迁移。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture99
  文件0违规、`flutter analyze` 无问题、format191 文件0改；domain89、contracts2、
  adapters304、UI44、app70，总计 **509** 测试；Windows Release 成功（31.8s）。
- 本地提交（未 push/tag）：`8ef5af2` —
  `feat: add read-only capability manifest catalog audit`；随后 docs 收尾提交。

## 4. 验证与提交
