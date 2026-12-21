# LH-121 编程助手长程任务卡：工作区只读工具截断 UTF-16 代理对安全

> 状态：**已完成（2026-12-21）**。延续 LH-120，将同一截断安全应用到
> `workspace_read_only_tools.dart` 的 bash 输出摘要/前后段、单行 LSP 描述、
> working_set 动态上下文截断；新增 workingSetDynamicContext emoji 边界测试。

## 1. 问题与修复

- 审计发现 `workspace_read_only_tools.dart` 多处直接 `substring(0,…)`：
  `_bashCommandSummary` 240 chars、`_clipBashOutput` 前后 edges（tail 可能从
  low surrogate 开始）、`_singleLineClip`（LSP 描述）、
  `workingSetDynamicContext` head 与 keep<=0 fallback。边界落 emoji 代理对会
  返回孤立 surrogate，压缩上下文/工具输出可能未严格 UTF-8 编码。
- 生产修复（`workspace_read_only_tools.dart`，R1+0/无 schema/prompt/依赖变化）：
  - 新 `_clipUtf16Head(text,maxChars)`：maxChars<=0→''；否则看 end-1 若 high
    surrogate(D800..DBFF) end--；返回 substring(0,end)；
  - 新 `_clipUtf16Tail(text,maxChars)`：maxChars<=0→''；start=len-maxChars；
    若 start 处为 low surrogate(DC00..DFFF) start++（跳过被截断的前字符低半）；
  - `_bashCommandSummary` 与 `_singleLineClip` 使用 `_clipUtf16Head`；
  - `_clipBashOutput` head/tail 用安全 helper，omitted 按实际 head/tail 长度计算；
    loop 结果超预算递减 edges 后最终 fallback `_clipUtf16Head`；
  - `workingSetDynamicContext` keep<=0/head 使用 `_clipUtf16Head`；
  - notice/预算上限/格式/字段不变；无新文件/接口/外部依赖。

## 2. 测试与证据

- `workspace_read_only_tools_test.dart` 新 `_hasUnpairedSurrogate` 与测试
  `workingSetDynamicContext bounds emoji state without unpaired surrogates`：
  通过真实 `working_set` set 写入 goal=`'😀'*1000`（2000 UTF-16 units，合法上限）；
  对 maxChars=500..510 调用 `workingSetDynamicContext`；
  每个结果 length<=limit、包含 `working_set context truncated at $limit chars`、
  无孤立 surrogate（对象/emoji 逐个检查 high/low）。
  定向测试 passed。
- 其他三个私有 helper（bash summary、bash output clip、singleLineClip）由同一
  helper 代码审计覆盖，未各自做真实工具行为端到端；不宣称完全覆盖。

## 3. 成本/风险/回滚

- R1+0；截断仅多一次 codeUnitAt 判断；head 可能少保留1 UTF-16 unit，tail 可能
  从下一个 code unit 开始；正常纯 BMP 输出不变。无额外内存/IO。
- 回滚：移除两 helper，恢复旧 substring 分支与新 test 恢复 LH-120。

## 4. 交付结果/验证

- 生产：workspace_read_only_tools.dart 安全 head/tail helper + 4类截断路径改用。
- 测试：新 workingSetDynamicContext emoji boundary 真实状态测试。
- 全量：**341 测试**通过（domain47/contracts2/adapters231/UI36/app25）、
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功；无新依赖。
- 文档：README/AGENTS/roadmap/architecture/quality §4.148。
- 本地提交（未 push/tag）：`<LH121_FEAT_HASH>` —
  `fix: keep workspace read-only truncation surrogate-safe`；随后
  `docs: close LH-121 workspace clipping batch`。

## 5. 未验证与后续

- 仅 workspace_read_only_tools 的4类截断路径；仓库其他直接 substring 未全仓
  审计；未做真实 provider UTF-8 编码端到端/其他平台/真实模型 A/B；完整 CUA/
  工程深化待续。
