# LH-122 编程助手长程任务卡：截断审计续篇（truncator/LSP/test parser/工作区输出）

> 状态：**已完成（2026-12-21）**。延续 LH-120/121，修复剩余直接 substring/
> 切片路径：ToolOutputTruncator 上下文压缩 head/tail、language_server_client
> stderr摘要/缓冲、test_failure_parser 测试名摘要、workspace_read_only_tools
> 剩余匹配预览/输出spill/失败提示/evidence clip/query 长度路径。

## 1. 问题与修复（R1+0/无 schema/prompt/依赖变化）

1. `tool_output_truncator.dart`：清空/格式化后按 `substring(0,head)` 与
   `substring(len-tail)` 切分，可能拆 emoji 代理对；新增文件内
   `_clipUtf16Head/_clipUtf16Tail`；循环中以实际 headText/tailText 长度计算
   marker omitted 与 total，返回 `$headText$marker$tailText`；fallback 使用
   `_clipUtf16Tail(cleaned,max)`。禁用/清洗/预算/标记不变。
2. `language_server_client.dart`：新增文件内 `_clipUtf16Head`；stderr流缓冲
   `chunk.substring(0,room)` → `_clipUtf16Head(chunk,room)`（room可为0→空）；
   `_stderrText` 500 chars摘要改用安全 helper。
3. `test_failure_parser.dart`：新增 `_clipUtf16Head`；`_cleanTestName` 240 chars
   摘要改用安全 helper；不改解析/计数/失败名去重。
4. `workspace_read_only_tools.dart`（复用 LH-121 `_clipUtf16Head/Tail`）：
   - 搜索匹配行 preview（300 chars）→ head；
   - bash 大输出 shown 的头部12000/尾部8000 → head/tail；
   - run_check failure hints 单行300 → head；
   - evidence clip(value>10000) 头5000/尾4000 → head/tail；
   - workspace symbols query 截300 → head；
   - 不动 hash hex substring(0,24)/tab 定位等 ASCII 确定边界。

## 2. 测试与证据

- `tool_output_truncator_test.dart` 新 `_hasUnpairedSurrogate` 与真实截断器
  测试 `emoji output truncation keeps head and tail surrogate pairs intact`：
  `ToolOutputTruncator().truncate('😀'*300, enabled:true, maxCharacters:300)`；
  输出 length<=300、含“已截断”、无孤立 surrogate、startsWith/endsWith 😀；
  旧 head=195/tail=175 都落在代理对中（修复前预期失败；修复后通过）。
  原4个 truncator tests 保持。
- `workingSetDynamicContext bounds emoji state without unpaired surrogates`
  重跑 passed。
- 注意：LSP stderr buffer、test parser、workspace 其他5处由相同安全 helper
  代码审计覆盖，未各自建立真实工具行为用例；不声称全覆盖。

## 3. 成本/风险/回滚

- R1+0；多一次 codeUnitAt/分支；head 少保留1 UTF-16 unit、tail 可能从下一个
  unit 开始，正常 BMP 输出不变；truncator marker omitted 按实际截掉长度计。
- 回滚：移除本批 helper 改动与 truncator test，恢复 LH-121；无迁移/依赖。

## 4. 交付结果/验证

- 生产：4个文件的截断路径改用 surrogate-safe head/tail。
- 测试：truncator 新 emoji head/tail test；原测试与 working_set emoji 重跑。
- 全量：**342 测试**通过（domain47/contracts2/adapters232/UI36/app25）、
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.149。
- 本地提交（未 push/tag）：`<LH122_FEAT_HASH>` —
  `fix: keep remaining truncation paths surrogate-safe`；随后
  `docs: close LH-122 remaining truncation safety batch`。

## 5. 未验证与后续

- 剩余直接 substring 未逐行审计/替换（如 sha hex/ASCII 确定边界已确认安全；
  其他非截断用 substring 不属本批）；未做真实 provider UTF-8 端到端/其他平台/
  真实模型 A/B；完整 CUA/工程深化待续。
