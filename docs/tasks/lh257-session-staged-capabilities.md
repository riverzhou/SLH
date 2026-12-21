# LH-257 编程助手长程任务卡：ADR0014 首切片——会话内 staged capability 声明

> 状态：**已完成（2026-12-22）**。用户“按你的建议走”接受 ADR0014 首版边界后，
> 实现受控 C6 宿主的第一个安全切片：在同一 `capabilityManifestRead` 门控下
> 新增 `capability_manifest_stage` / `capability_manifest_staged`，只做当前会话
> 内存中的已校验声明暂存/列出，默认禁用，不持久化、不注入、不执行。

## 1. 实现

- `_Workspace` 新 `_stagedCapabilities` 内存 Map（id→manifest/relativePath/hash），
  新工具实例清空；无 gate 两者不注入。
- `capability_manifest_stage(path)`：复用 `_canonicalExisting` containment、
  ≤64KiB、strict UTF-8、`decodeCapabilityManifestJson`（重复键/unknown/边界）；
  成功入内存最多 8 个，重复 session id 拒绝；返回 `staged in this session only`
  / `NOT persistently installed, enabled or executed` / persist=false/
  enabled=false/injected=false + sha256；失败不写入状态。
- `capability_manifest_staged({})`：按 id 排序输出 `staged: N of 8`，每项仅
  `id@vN kind=... file=... sha256:... enabled=false injected=false`，不含 raw
  prompt/evidence/limitation；非持久/未实现启用/未执行。
- 无新依赖/文件写入/持久存储/网络/prompt 注入/权限；ADR0014 状态更新为
  Accepted（分片实现中），并追加本切片注记；其余真实安装/启用/执行/隔离/
  审批/卸载回滚仍待后续实现。

## 2. 测试与限制

- 扩现有 `capability_manifest_audit_tool_test.dart`：默认无 gate 断言补两新
  工具；新 +1 test（adapters304→**305**、总509→**510**）：初始 staged0 →
  stage alpha成功含 session-only/NOT persist/hash/persist=false/enabled=false/
  injected=false → staged1/8 列出 id/kind/file/hash/无 raw sentinels → 重复
  stage 拒绝 → invalid manifest 不写入/拒绝 → 新工具实例 staged 回0（会话内存
  不持久）。定向该文件6/6通过；format/analyze无问题；format191/arch99不变。
- 限制：仅会话内存声明暂存，不跨重启用；无磁盘安装/启用/调用/权限审批/
  卸载/隔离；不把暂存当作插件可信或可运行；仅 Windows。

## 3. 验证与提交

- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture99
  文件0违规、`flutter analyze` 无问题、format191 文件0改；domain89、contracts2、
  adapters305、UI44、app70，总计 **510** 测试；Windows Release 成功（44.6s）。

## 4. 提交

- 本地提交（未 push/tag）：`0d60e86` —
  `feat: stage validated capability manifests for the session only`；随后 docs 收尾提交。
