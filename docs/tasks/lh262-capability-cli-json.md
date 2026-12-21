# LH-262 编程助手长程任务卡：声明管理 CLI 的 list --json 输出

> 状态：**已完成（2026-12-22，仅小幅 CLI 扩展）**。为 `slh_capabilities`
> 新增 `list --json`：固定 `slh.capabilities.v1` 仅公开声明元数据，不输出 raw
> prompt/evidence/limitation；`--json` 与其它命令同用时返回 64，文本输出不变。

## 1. 实现与输出协议

- `capability_manifest_cli.dart`：解析 `--json`（可与 `--store`/命令任意顺序），
  仅允许 `list`；`--json` 用于 install/upgrade/uninstall 等返回 64
  `--json 仅可与 list 一起使用。`；usage 增一行 `[--json] list` 与协议说明。
- `list --json` 单行 JSON：`schema:'slh.capabilities.v1'`，`declarations` 按store
  当前 id 排序，每项仅 `id/version/kind/sha256/stored_file_name/enabled:false/
  executed:false`；不包含 raw 内容/绝对 source/store 路径/密钥/时间；
  文本 list 输出/退出码/安装/升级/卸载逻辑不变；无新依赖/权限/网络/执行。

## 2. 测试与限制

- 扩既有 `capability_manifest_cli_test.dart` 第一直接 test（无新计数，仍514/
  app72/adapters307/UI44/domain89/contracts2、format196/arch101）：解析
  `--store … --json list`，断言 schema/declarations1/id/version/enabled=false/
  executed=false/无raw sentinel；`install … --json` 返回64；后续升级/卸载/
  子进程测试继续。定向该文件2/2通过；format/analyze无问题。
- 限制：JSON 只覆盖 list，不提供机器可读 install/upgrade/uninstall 结果；仍
  仅声明元数据 CLI，无 UI/模型工具/真实启用/执行/审批/隔离；仅 Windows。

## 3. 验证与提交

- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture101
  文件0违规、`flutter analyze` 无问题、format196 文件0改；domain89、contracts2、
  adapters307、UI44、app72，总计 **514** 测试；Windows Release 成功（4.8s）。
- 本地提交（未 push/tag）：`de35bf4` —
  `feat: add machine-readable capability declaration list`；随后 docs 收尾提交。

## 4. 提交

（待 docs commit 后填入 hash。）
