# LH-187 编程助手长程任务卡：受控只读 capability manifest 审计工具

> 状态：**已完成（2026-12-21）**。复用 LH-186 严格 JSON decoder，新增默认不存在
> 的 `capability_manifest_audit(path)`，仅在显式 opt-in 的 edit 工具集中注入；
> 只读单文件、≤64KiB、workspace containment、输出有界摘要＋sha，不安装/启用/执行。

## 1. 生产

- `_Workspace.auditCapabilityManifest`：`path` required string，canonical existing +
  symlink containment；必须文件、≤65536 bytes、严格 UTF-8；调用
  `decodeCapabilityManifestJson`；错误只含项目 authored reason，不回显原文/原始值。
  输出 id/version/kind、display/description chars、scopes、permission strings、
  budget counts、prompt fragments id@version/declared tokens、qualityEvidence chars、
  knownLimitations count、default_enabled:false、file relative path+sha256。
  不返回 prompt fragment content/quality evidence/limitation text/裸 raw manifest；
  不写 _observedHashes/不写文件、不产生tool/prompt/injection。
- `_readOnlyTools`新增可选注入 `capability_manifest_audit`（readOnly:true，input只
  path，additionalProperties false），默认false；`createCodingWorkspaceTools`新
  optional `capabilityManifestRead=false`，默认/只读工厂均无该tool。
- app chat_bootstrap 仅 edit code mode 且 observe && `SLH_CAPABILITY_MANIFEST_READ`
  真值才传true；CLI `buildCliCodeSession`新opt-in参数，bin从同env flag读取，且
  observe/edit门控；默认关闭。无新依赖/存储/网络/设置/UI/审批；不需要approval因为
  是纯只读显式opt-in，仍无系统级沙箱。format155/arch81。

## 2. 测试

- 新4 adapters test：默认只读/edit均无tool；enabled摘要/不泄露sentinels/hash/
  不改变文件/无install tool；duplicate/unknown manifest拒绝且不回显；escape/
  missing/directory/invalid UTF-8/>64KiB拒绝。
- adapters262→**266**，总389→**393**；format155/arch81。

## 3. 成本/限制/回滚

- 默认注入false时0 schema/prompt/调用/文件IO；显式开无新后台/网络/安装。
- 后续补CLI真实gate test（apps/slh_app/test/cli_code_session_test.dart）：readonly默认/
  edit默认/observe默认/edit opt-in/readonly opt-in均无audit工具；edit+observe+显式
  capabilityManifestRead才含 readonly:true工具，且不注入systemPrompt/不创建approval
  broker。app bootstrap仍仅经analyze/build/既有app套件覆盖，无独立工具面断言。
- 工具只审计本地声明，不是可信插件源/签名/安全执行；未新增安装/卸载/UI/审批/
  真实插件模型A/B；JSON/文件读取受界但读取内容按untrusted处理。C6仍只有审计切片。
- 回滚移除方法/条件tool/optional参数/app+CLI wiring/新test/docs恢复LH-186。

## 4. 验证/提交

- 全量（temp真实servers，未设置manifest gate）：domain`+62`、contracts`+2`、
  adapters`01:08 +266`、UI`00:04 +38`、app`00:02 +25`、format155、架构81 0违规、
  analyze/Windows Release成功；日志未入库。
- 本地提交（未push/tag）：`4519491` —
  `feat: add gated capability manifest audit tool`；随后docs收尾。
