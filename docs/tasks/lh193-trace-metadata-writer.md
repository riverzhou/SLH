# LH-193 编程助手长程任务卡：Windows-first 原子新建 trace 元数据导出 writer

> 状态：**已完成（2026-12-21）**。adapters library primitive
> `writeNewTraceMetadataFile(path, records)`：显式新路径、仅Windows当前验证、
> sibling temp exclusive create+flush+rename不覆盖，最多2000记录/≤1MiB；无模型
> tool／自动捕获／回放UI／新依赖。

## 1. 生产

- 新 `packages/slh_adapters/lib/src/code/trace_metadata_writer.dart`，adapters export：
  - 非Windows UnsupportedError（Windows-first，不假称跨平台已验证）；
  - records≤2000、metadata-only encode；每行≤4KiB由codec，总UTF8≤1MiB；
  - 目标必须不存在（followLinks:false任何类型拒绝覆盖）；父目录必须已存在
    directory，不自动创建；
  - 唯一sibling temp `${target}.slh-tmp-$pid-$random` exclusive create；
  - writeOnly+flush，rename前再次检查目标不存在；Windows rename不覆盖；异常删除
    temp（best-effort）并rethrow原错误，不报成功；
  - 空记录写零字节新文件；成功不留temp；没有捕获/自动写/回放/网络/新依赖/prompt。
- 不更改默认app/CLI/工具面；format163→165（新增2文件），架构84→85 0违规。

## 2. 测试

- 新4 adapters tests：新文件写入后reader roundtrip/无temp残留/无raw字段；空export
  零字节；existing destination拒绝且原内容不变/无temp；missing parent、directory
  目标、2001 records拒绝且无目标/残留。
- adapters270→**274**，total418→**422**，format165/arch85。

## 3. 成本/限制/回滚

- library primitive不是模型工具；默认无I/O/不自动采集；文件由调用者显式提供新路径。
- 仅Windows真实验证，macOS/Linux/Unix rename/权限尚未验证且当前显式Unsupported；
  未证明进程崩溃后temp清理/断电持久性/文件ACL/其他并发命名碰撞；未接真实model
  events/capture gate/CLI/UI/只读replay/加密签名。
- 回滚删writer/export/4 tests/docs恢复LH-192。

## 4. 验证/提交

- 挂载temp真实servers、manifest/trace gates未设：domain`+82`/contracts`+2`/
  adapters`01:00 +274`/UI`00:04 +38`/app`00:02 +26`、format165/架构85 0违规/
  analyze/Windows Release成功；日志未入库。
- 本地提交（未push/tag）：`<LH193_FEAT_HASH>` —
  `feat: add Windows-first new-file trace metadata writer`；随后docs收尾。
