# LH-185 编程助手长程任务卡：C6 严格纯 domain capability manifest Map decoder

> 状态：**已完成（2026-12-21）**。ADR0012最小纯domain切片；不是插件安装/执行，
> 不新增IO/tool/gate/settings/依赖。

## 1. 生产

- 新 `packages/slh_domain/lib/src/capabilities/capability_manifest_decoder.dart`，
  domain library导出 `decodeCapabilityManifestMap(Map<String,Object?>)`。
- 严格top-level/fragment未知字段拒绝；id/display_name/description/version/kind/
  allowed_scopes/permissions/budgets/quality_evidence/limitations/prompt_fragments
  类型、长度/数量/上界、kind/scope枚举、重复scope/permission/fragment id拒绝；
  只接受int（bool不接受）与非负有界预算；prompt tokenCost正数且聚合≤prompt预算；
  返回现有不可变CapabilityManifest/defaultEnabled=false；构造函数ArgumentError
  转FormatException且不携带原始输入值。
- map-only无JSON解码/IO/网络/执行/插件加载；无新依赖/tool/gate/设置/UI；format
  151→153（新增2 Dart文件）、架构80→81文件0违规。

## 2. 测试

- 新domain test文件7 tests：valid完整/最小默认、未知字段top+fragment、必需字段/
  类型/枚举/重复/permission pattern/limit、预算bool/负数/上限/聚合超预算、
  fragment缺失/重复/非map、集合长度等；domain49→**56**，total376→**383**。

## 3. 成本/限制/回滚

- 默认不注入任何prompt/tool/后台；R1 0；纯校验CPU/内存有界；不验证JSON字节
  重复键/64KiB解析层/workspace canonical/provenance/签名/安装卸载/UI/模型A/B。
- 回滚删除decoder/export/test/docs恢复LH-183。

## 4. 验证/提交

- 全量（temp真实web/YAML/C#/Bash/PHP servers）：**383 tests**通过（domain56/
  contracts2/adapters262/UI38/app25）、format153、架构81文件0违规、analyze/
  Windows Release成功；日志未入库。
- 本地提交（未push/tag）：`<LH185_FEAT_HASH>` — `feat: add strict capability
  manifest map decoder`；随后docs收尾。

