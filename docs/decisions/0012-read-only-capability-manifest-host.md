# ADR 0012：只读可审计能力清单宿主（Proposed，尚未实现）

> 日期：2026-12-21。状态：**Proposed**。用户已授权 C6 方向，但尚无真实插件
> 安装；本 ADR 只规定第一个最小只读切片与未决边界，不把授权当已实现。

## 背景与目标

现有 `capability_skeleton.dart` 提供纯 domain 的 id/version/scope/budget/默认关闭
骨架；没有真实 manifest 解码、磁盘读取、权限审计或卸载。C6 要求每项单独任务卡/
ADR/边界与真实证据。先做一个**不执行任何插件代码、不注入任何 prompt/tool、不改变
setting**的只读 manifest 审计切片，为后续可选宿主建立可验证入口。

## 提议的最小切片（未来实现）

1. 纯 domain 层 `decodeCapabilityManifest`：输入为已解码的有限 Map 或受限 JSON
   字符串（≤64KiB、≤2000节点、深度≤16、无重复键/非法 surrogate/NaN/超长字符串），
   输出已有 `CapabilityManifest` 或具体拒绝原因；未知字段默认拒绝，不做宽松猜测。
2. 字段严格复用现有模型且设置硬上限：id/displayName/version/kind/description/
   allowedScopes/requiredPermissions/maxPromptTokens/maxToolSchemaTokens/
   maxPerTurnCalls/maxConcurrentCalls/maxOutputTokens/promptFragments/
   qualityEvidence/knownLimitations。prompt fragment content 不执行，不在本轮
   注入；完整声明必须在预算内，重复id/非法kind/未知scope拒绝。每个字段有独立
   长度/数量上限，不把输入全部复制到错误文本。数字只接受整数且在安全上界。
3. adapter 只读导入工具（未来，显式路径）：要求进程环境 gate
   `SLH_CAPABILITY_MANIFEST_READ=1` + edit/observe 既有模式，路径必须在显式
   workspace 内，canonical/realpath/symlink 防越界，文件≤64KiB；不访问网络/
   registry/用户 profile/任意目录。默认关闭时零工具/零prompt/零调用/零文件读取。
   不安装、不复制源码、不加载 DLL/JS、不执行命令、不启用 capability。
4. 输出只列验证后的 id/version/kind/scopes/permissions/budget 计数/qualityEvidence
   长度与 knownLimitations，标注 manifest 与文本 untrusted；不输出未知字段值或
   完整原始内容，不落盘历史；多次读取仅当前调用内存。
5. 不做真实安装/卸载/市场/自动更新/签名认证；后续安装必须另立 ADR：
   写入边界、完整性/来源信任、隔离执行、权限逐次审批、升级兼容、回滚和真实
   可卸载测试均未解决前不启用。此切片最多回答“这个本地声明是否满足 schema”，
   不代表插件可信或已运行。

## R1/R5 成本与回滚

- 默认关闭时 0 token/0 schema/0 后台/0 文件 I/O；开启时只读工具描述与 schema
  必须保持小，预算字段不是实测 token。无新依赖；可完全移除 tool/parser 回滚。
- 用户流程收益是审计本地能力声明/预算，不是新增模型路由或扩展权限。真实模型
  A/B 与用户价值尚未验证，故不默认注入。

## 未决验收点

- 需先决定 manifest JSON 规范（含 uninstall/来源 provenance 的最小可审计字段）
  与是否签名；没有签名不得宣称为可信来源。
- JSON 重复键检测需要保留原始字符串解析策略或用受限 tokenizer，不能只依赖
  `jsonDecode` 丢重复键；需真实畸形/超大/递归/Unicode 边界测试。
- 未实现 workspace 读取接缝前不做生产工具。读取只证明 schema，不执行/不安装。

## 结论

记录 C6 的第一个 Proposed 只读设计切片与安全边界。最初只记录Proposed，后续按
既有用户授权实现了下面的纯domain map decoder最小切片；仍**没有**JSON reader、
workspace tool/gate、插件安装或执行。整份ADR仍Proposed，下一实现轮须继续满足
未决验收点或修订ADR，并保留真实证据与限制。

## 已实现的最小纯 domain 切片（2026-12-21，LH-185）

- 已新增 `decodeCapabilityManifestMap(Map<String,Object?>)`，只处理调用者已经
  解析好的受限 Map；不读文件/JSON字节/网络，不安装/执行/注入任何插件，不新增
  tool/gate/settings/UI。因此它不是完整插件宿主，也不代表整份 Proposed 内容已
  实现。
- 严格未知字段拒绝（manifest/fragment），字段长度/数量/整数上界、kind/scope
  枚举与重复拒绝、permission pattern/去重、prompt fragment 必填/预算聚合，返回
  现有 `CapabilityManifest`（默认关闭）；只读 model 的非敏感验证事实，错误不含
  原始输入值。7 个 domain 单测覆盖有效/最小/畸形/预算/上限。
- 2026-12-21 LH-186 又新增纯domain `decodeCapabilityManifestJson`：64KiB UTF-8/
  code-units、深度16、节点2000、重复键/Unicode转义别名/嵌套fragment重复拒绝，
  通过后jsonDecode再复用严格Map decoder；Map新增unpaired UTF-16 surrogate拒绝；
  6 domaintests通过。仍无文件I/O/tool/gate/输出UI/签名/安装执行，不声称插件可用。
- 2026-12-21 LH-187 实现受控只读工具 `capability_manifest_audit(path)`：仅显式
  `capabilityManifestRead` opt-in（app/CLI为 edit+observe+process env gate）注入，
  默认/只读工厂无工具；复用canonical/symlink containment、≤64KiB严格UTF-8、LH-186
  JSON decoder；输出仅摘要/计数/sha，不泄露raw prompt content/evidence/limitations，
  不安装/启用/执行、不写文件；4 adapter tests。未新增审批/UI/存储/网络/后台。

  真实安装隔离/模型效果与UI；继续按Proposed未决验收点另行实现。

## 只读目录审计注记（LH-253，2026-12-21）

- 在既有 `capabilityManifestRead` 门控下新增只读 `capability_manifest_catalog`：
  显式 `paths` 1..8 个 workspace-contained manifest，每份≤64KiB、strict UTF-8/
  decoder、重复/无效拒绝，输出排序后的摘要与 sha256，无 raw prompt/evidence/
  limitation，不安装/启用/执行/注入/写盘。它仍只读声明审计，不是插件宿主；
  ADR 仍 **Proposed**，实际安装/启用/执行/隔离仍需后续 ADR 与用户确认。
