# LH-263 编程助手长程任务卡：声明管理 CLI 全部命令的 --json 结果

> 状态：**已完成（2026-12-22，仅小幅 CLI 扩展）**。在 LH-262 `list --json`
> 基础上扩展 `install`、`upgrade`、`uninstall` 的 `--json` 输出，统一
> `slh.capabilities.v1`，只输出操作/公开元数据/删除 id，错误仍写 stderr。

## 1. 协议与实现

- `capability_manifest_cli.dart`：取消“--json 仅 list”限制/64 分支；
  install/upgrade 输出 `{schema:'slh.capabilities.v1', operation:'install'|'upgrade',
  declaration:{id,version,kind,sha256,stored_file_name,enabled:false,executed:false}}`；
  uninstall 成功输出 `{schema:'slh.capabilities.v1', operation:'uninstall',
  id:<id>, removed:true}`。列表协议保持；文本输出/退出码64/65/66/错误stderr不变；
  输出不含raw prompt/evidence/limitation/绝对路径/密钥。
- 仍仅禁用声明副本管理；无 UI/模型工具/真实启用/审批/隔离/执行/联网/新依赖。

## 2. 测试与限制

- 扩既有直接 CLI test（无新计数，仍514/app72/adapters307/UI44/domain89/
  contracts2、format196/arch101）：install重大--json 返回0并 decode schema/
  operation/declaration id/version/enabled=false/executed=false；upgrade --json
  decode operation/version3；uninstall --json decode operation/id/removed=true；
  列表JSON及真实子进程文本 install/list 继续。定向该文件2/2通过；format/analyze
  无问题。
- 限制：JSON错误仍为纯文本stderr；未做schema版本兼容/机器可读错误对象；
  仍是声明管理CLI，无UI/模型工具/启用/执行/隔离；仅Windows。

## 3. 验证与提交

- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture101
  文件0违规、`flutter analyze` 无问题、format196 文件0改；domain89、contracts2、
  adapters307、UI44、app72，总计 **514** 测试；Windows Release 成功（6.3s）。
- 本地提交（未 push/tag）：`2b27e3d` —
  `feat: return JSON results for all capability declarations commands`；随后 docs 收尾提交。

## 4. 提交

（待 docs commit 后填入 hash。）
