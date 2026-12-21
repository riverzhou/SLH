# LH-272 编程助手长程任务卡：从安装 store 读取经校验的已安装声明

> 状态：**已完成（2026-12-22，纯读取 API）**。为未来可信 host 提供从
> `CapabilityManifestInstallStore` 读取完整已安装声明的窄 API：
> `readInstalledManifest(id)` 重新校验存储记录/严格解码/名称一致性后返回
> `CapabilityManifest?`；仅声明读取，不启用/注入/执行/写 workspace。

## 1. 实现与安全边界

- `capability_manifest_install_store.dart` 新增
  `CapabilityManifest? readInstalledManifest(String id)`：空id→null；store
  不存在→null；store非目录/目标非普通文件（含链接/目录）→FormatException；
  目标缺失→null；读取≤64KiB上限；strict UTF8 + `decodeCapabilityManifestJson`
  失败→`Stored capability manifest is invalid.`；manifest.id必须等于请求id
  （记录文件名由sha256(id)派生，防错配）否则FormatException；成功返回
  validated `CapabilityManifest` 供受信host使用。没有新增权限、存储格式、
  IO写入、网络、执行、prompt/tool注入或模型工具；仍是库 primitive。

## 2. 测试与限制

- 扩既有 `capability_manifest_install_store_test.dart`（无新计数，仍adapters307/
  总526）：store不存在/未知id `readInstalledManifest` null；安装后返回版本2
  且 requiredPermissions/RAW prompt fragment内容属于受信读取结果；卸载后null；
  upgrade后返回版本3；tamper记录时抛FormatException。
- 定向该文件2/2通过；format/analyze无问题。限制：仅同步库primitive读取，无
  host wiring/完整权限模型/执行隔离；返回manifest仅给受信adapter/app层，不暴露
  给模型工具；仅Windows。

## 3. 验证与提交

- 全量（默认env，未设SLH_* gates/server路径；单次完整通过）：architecture105
  文件0违规、`flutter analyze`无问题、format203文件0改；domain95、contracts2、
  adapters307、UI48、app74，总计 **526** 测试；Windows Release成功（46.9s）。
- 本地提交（未 push/tag）：`8c0bdb6` —
  `feat: read validated installed capability manifest content`；随后 docs 收尾提交。

## 4. 提交

（待 docs commit 后填入 hash。）
