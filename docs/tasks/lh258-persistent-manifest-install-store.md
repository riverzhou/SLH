# LH-258 编程助手长程任务卡：ADR0014 第二切片——持久化 manifest 声明安装存储

> 状态：**已完成（2026-12-22）**。在 LH-257 会话暂存之后，为用户已接受的
> ADR0014 实现可信 composition-root 调用的声明安装库：只把校验后的本地
> manifest 原样复制到显式存储目录；不启用/执行/注入/联网，也不暴露为模型工具。

## 1. 实现

- 新公共 adapters `CapabilityManifestInstallStore(Directory root)`，从
  `slh_adapters.dart` 导出；记录 `InstalledCapabilityManifestRecord`（id/
  version/kind/sha256Hex/sourceRelativePath/storedFileName，仅元数据）。
- `installFromWorkspace(workspaceRoot, relativePath)`：仅接受非空/非绝对相对路径，
  canonical workspace/file 防 symlink 越界，文件存在/≤64 KiB strict UTF8 →
  `decodeCapabilityManifestJson`；explicit root 建目录后检查内置已安装 id
  重复拒绝（最多32），目标文件名为 `<sha256(id)>.json`（避免 id 中 Windows
  不适用的字符），若目标已存在/为链接拒绝；唯一临时文件 flush 后 rename，
  失败清理临时文件、不覆盖旧记录。
- `listInstalled()`：仅读 store 内合法 `<64hex>.json`，每份≤64KiB strict decoder，
  校验内容 id 的 sha256 等于文件名；损坏/篡改 fail-closed（FormatException），
  返回按 id 排序的不可变元数据记录。所有条目在此切片中默认禁用声明副本，无
  enable/execute/inject；不写 workspace/git/联网/新依赖/prompt；尚未接线 app/
  UI/CLI/模型工具，只有受信组合根可调用此库函数。

## 2. 测试与限制

- 新 `capability_manifest_install_store_test.dart` +2 tests（adapters305→**307**、
  总510→**512**）：真实 temp workspace/store 安装稳定 slug manifest（验证
  sha256/id/version/kind、存储字节等于源、源不变、list只元数据、重复id拒绝）；
  拒绝 ../outside 越界、非法 manifest、超过64KiB，不创建 store；安装后篡改存储
  文件 list抛 FormatException。
- 定向两 tests 2/2通过；format/analyze无问题。限制：库 primitive，尚未实际
  app 接线/UI 审批；无卸载/回滚接口、无启用/隔离/执行/网络/签名校验，source
  relative路径仅在 install 返回值中保留，list返回空 source；非 Windows 未验证。

## 3. 验证与提交

- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture100
  文件0违规、`flutter analyze` 无问题、format193 文件0改；domain89、contracts2、
  adapters307、UI44、app70，总计 **512** 测试；Windows Release 成功（32.3s）。
- 本地提交（未 push/tag）：`25741a8` —
  `feat: add persistent declaration-only capability manifest store`；随后 docs 收尾提交。

## 4. 提交

（待 docs commit 后填入 hash。）
