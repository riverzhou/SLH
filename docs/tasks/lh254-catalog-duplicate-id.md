# LH-254 编程助手长程任务卡：manifest catalog 重复 id 拒绝

> 状态：**已完成（2026-12-21，仅小幅代码/测试扩展）**。继续 C6 只读目录审计
> 边界：不同文件声明同一个 manifest id 时 catalog 必须 fail-closed，避免目录中
> 出现无法区分的声明；只读审计语义不变，不安装/启用/执行插件，ADR0012仍Proposed。

## 1. 实现与测试

- `auditCapabilityManifestCatalog` 新增 `seenIds`：在严格 decode 成功后按
  `manifest.id` 去重；重复（即使文件路径不同/内容不同）返回
  `Capability manifest catalog contains a duplicate manifest id.` 且整调用 isError，
  不输出任何部分目录/raw prompt/evidence/limitation；校验顺序：路径数/类型→
  canonical/containment→文件≤64KiB→strict UTF8/decode→重复文件→重复id。
  单文件 `capability_manifest_audit` 行为不变；无新依赖/权限/存储/prompt注入。
- 扩展既有 catalog test（无新增测试计数，仍 adapters304 / 总509）：新增
  `alpha-copy.json`（同 id catalog.alpha，不同文件路径），调用
  `paths:['alpha.json','alpha-copy.json']` 断言 isError、错误含
  `duplicate manifest id`、不回显 raw prompt sentinel。原有两份不同 id 成功/
  重复路径等回归继续通过；定向该 test文件5/5通过；format/analyze无问题。

## 2. 限制与验证

- 只对单次显式 catalog 调用内重复 id 拒绝，不建立跨调用全局注册表/持久化
  目录；同一文件的 manifest 多版本同id视为重复；不支持覆盖/重命名/安装/
  执行；仍仅 schema 声明形状审计；仅 Windows。
- 回滚：移除 `seenIds` 检查/新测试断言/文档即回 LH-253；无迁移。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture99
  文件0违规、`flutter analyze` 无问题、format191 文件0改；domain89、contracts2、
  adapters304、UI44、app70，总计 **509** 测试；Windows Release 成功（26.6s）。
- 本地提交（未 push/tag）：`d6a16f7` —
  `fix: reject duplicate manifest ids in capability catalog`；随后 docs 收尾提交。

## 3. 验证与提交
