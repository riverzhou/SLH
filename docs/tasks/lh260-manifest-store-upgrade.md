# LH-260 编程助手长程任务卡：manifest 声明存储版本升级与回滚路径

> 状态：**已完成（2026-12-22）**。补 ADR0014 的声明升级衔接：新增
> `CapabilityManifestInstallStore.upgradeFromWorkspace`，只升级已安装同 id
> 的声明副本到严格更高 version；保持仅声明库、无启用/执行/注入。

## 1. 实现与边界

- 将 install 的 workspace source 校验抽取为内部 `_readWorkspaceManifest`
  （非空/非绝对相对路径、canonical workspace/file 防 symlink 越界、≤64 KiB
  strict UTF8、strict manifest decoder、sha256），install/upgrade共用；install
  原有行为/文案/原子临时文件 rename 不覆盖旧记录保持。
- 新 `upgradeFromWorkspace({workspaceRoot,relativePath})`：要求 store directory
  存在且已安装相同 id（否则 FormatException）；新 version 必须严格大于已装
  version，否则拒绝且不改旧文件；先写唯一 temp 新字节 flush，旧 target 改名
  到唯一 `.slh-old-*` 备份，new temp rename 到 target，并 read-back sha256 与
  新源一致；成功后删备份；任何步骤失败清理 temp、删除新 target（若出现）并把
  备份 rename 回 target（失败不吞原异常且不静默删备份）；返回新元数据记录。
- 只管理该 store 自己的禁用声明副本，不改 workspace 源/不联网/不新增依赖/
  gate/UI/模型工具；未实现真实启用/权限审批/隔离执行/签名/自动更新。

## 2. 测试与限制

- 扩既有 `capability_manifest_install_store_test.dart`（无新增计数，仍512 /
  adapters307/UI44/app70、format193/arch100）：valid version2安装→再安装重复
  id拒绝→uninstall/reinstall→v3 upgrade成功（version/hash/list单条、store字节
  等于v3、无 `.slh-*` temp/backup残留）→用v2 downgrade再次upgrade拒绝且list
  仍v3、未改旧文件；第二test再验未知id upgrade拒绝，原boundary/tamper tests保持。
  定向该文件2/2通过；format/analyze无问题。
- 限制：只升version数字，不验证插件语义/兼容性/签名；升级失败回滚分支虽有
  代码路径但未做故障注入/意外中断恢复测试；无备份保留/降级/并发锁/崩溃恢复；
  未接 app/UI/CLI；仅Windows。

## 3. 验证与提交

- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture100
  文件0违规、`flutter analyze` 无问题、format193 文件0改；domain89、contracts2、
  adapters307、UI44、app70，总计 **512** 测试；Windows Release 成功（17.3s）。
- 本地提交（未 push/tag）：`5150eeb` —
  `feat: add rollback-safe manifest declaration upgrades`；随后 docs 收尾提交。

## 4. 提交

（待 docs commit 后填入 hash。）
