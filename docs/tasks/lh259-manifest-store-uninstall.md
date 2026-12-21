# LH-259 编程助手长程任务卡：manifest 声明存储受控卸载

> 状态：**已完成（2026-12-22，仅小幅代码/测试扩展）**。为 LH-258 的
> `CapabilityManifestInstallStore` 补 `uninstall(id)`：只删除本 store 自己的
> 声明副本，不删除源 workspace manifest/目录/其它文件；无执行/启用/注入。

## 1. 实现与边界

- `uninstall(String id)`：空 id/不存在返回 false；store 非目录/目标为链接或非
  常规文件/读取超过64KiB/strict decoder失败/id不匹配均 fail-closed
  FormatException，不删除；只有校验通过且 id 匹配后才 `deleteSync` 目标副本，
  返回 true。之后可重新从仍存在的 workspace 源安装；源文件字节不变。
- 复用已有 store root 与 `sha256(id).json` 定位；不递归删目录、不触碰外部源/
  workspace/git；无新增权限/依赖/网关/模型工具/存储位置；条目依旧声明副本、
  不启用/执行/注入。
- 扩展 `capability_manifest_install_store_test.dart` 既有第一 test（无新增计数，
  仍 **512**、adapters307/UI44/app70、format193/arch100）：安装后 uninstall
  未知id=false；uninstall已知id=true→列表空、源字节不变、再卸载false→可重复
  安装并重新列出。第二 test 继续覆盖 boundary/tamper。

## 2. 限制与验证

- 仅库 primitive；尚未接 app/UI/CLI/模型工具。无备份/回收站、版本升级、权限
  变更或执行；损坏记录 fail-closed 不删除（需用户/后续维护处理）；仅Windows。
- 回滚：移除 uninstall 方法/新增断言/文档即回 LH-258；无迁移。
- 全量（默认 env，未设 SLH_* gates/server 路径）：首轮完整门中真实 UIA
  `desktop_scroll posts approved single up and down wheel notches` 短暂失败
  （Expected contains 'Wheel up 1'；其它包通过）；保留原失败、隔离重跑该 test
  1/1通过、随后默认完整全量门重跑单次通过：architecture100 文件0违规、
  `flutter analyze` 无问题、format193 文件0改；domain89、contracts2、adapters307、
  UI44、app70，总计 **512** 测试；Windows Release 成立（4.6s）。未弱化断言。
- 本地提交（未 push/tag）：`29e063b` —
  `feat: allow safe uninstall of an installed manifest declaration`；随后 docs 收尾提交。

## 3. 提交

（待 docs commit 后填入 hash。）
