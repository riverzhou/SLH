# LH-192 编程助手长程任务卡：显式路径只读 trace 元数据文件读取器

> 状态：**已完成（2026-12-21）**。新增 adapter library primitive
> `readTraceMetadataFile(path)`：只读显式本机文件、≤1MiB、UTF8/CRLF有界、复用
> LH-191批次decoder；不是模型工具，无capture/sink/replay UI/写入。

## 1. 生产

- 新 `packages/slh_adapters/lib/src/code/trace_metadata_reader.dart`，adapters
  library导出：
  - `FileSystemEntity.typeSync(followLinks)`：notFound→FileSystemException；
    非regular file（目录等）→FormatException；
  - file.length>1MiB拒绝；readAsBytes后再次检查实际bytes上限；
  - utf8.decode严格，非法UTF8拒绝；
  - LineSplitter处理LF/CRLF；复用decodeTraceRecordJsonLines（≤2000/index递增/
    单行≤4KiB/重复key/unknown拒绝）；空文件返回空列表；只读不改文件。
- 非模型tool/无capture gate/无写盘/无创建目录/无网络/无新依赖/无prompt；调用方
  需选择明确本机路径，当前未接app UI/CLI/replay。format161→163（新增2文件），
  架构83→84文件0违规。

## 2. 测试

- 新4 adapters tests：真实temp CRLF/trailing newline文件3记录读取、文件sha/
  目录列表不变；空文件合法；missing FileSystemException/目录/invalid UTF8/>1MiB
  拒绝；missing index/duplicate index/超4KiB单行拒绝。
- 初版目录被File.exists判missing，改为先typeSync区分notFound与非regular，重跑通过。
- adapters266→**270**，total414→**418**，format163/arch84。

## 3. 成本/限制/回滚

- 纯显式只读文件I/O，无自动采集/默认工具/prompt；文件读取后解析限制≤1MiB，
  非流式避免大文件；无symlink特殊策略（读取显式用户路径）。
- 未验证/未实现真实capture文件、writer/权限/清理、只读replay UI、app/CLI接入、
  加密/签名/模型事件；不把reader称可回放trace产品功能。
- 回滚删除reader/export/test/docs恢复LH-191。

## 4. 验证/提交

- 挂载temp真实servers、manifest/trace gates未设：domain`+82`/contracts`+2`/
  adapters`00:58 +270`/UI`00:08 +38`/app`00:04 +26`、format163/架构84 0违规/
  analyze/Windows Release成功；日志未入库。
- 本地提交（未push/tag）：`<LH192_FEAT_HASH>` —
  `feat: add bounded read-only trace metadata file reader`；随后docs收尾。
