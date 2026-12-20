# LH-100 编程助手长程任务卡：browser_interact 最终输出脱敏填值原文

> 状态：**已完成（2026-12-21）**。用户已对 C4 C/AB 全部授权。本轮修复
> browser_interact 最终 URL/title/AX 输出可能回显 fill 文本的隐私边界缺口；
> 不改 schema/动作/审批/预算/prompt，无新工具/依赖。

## 1. 问题

- LH-95/97 已保证 fill text 不出现在审批 request、gateway tool detail 与工具
  错误文本；但成功结果的 final URL/title/AX outline 来自页面，页面可能把用户
  刚填入的文本显示在标题/DOM/URL query 中（LH-97 测试曾断言输出含 `Ada Lovelace`
  / `saved Ada Lovelace`），与“不显示或记录输入文本到日志/证据”的边界声明
  冲突。最终输出返回给模型/用户并可能进入会话上下文，应脱敏。

## 2. 修复

1. `_runApprovedBrowserInteract` 在收集成功的 final URL/title/AX name 前，构建
   本次 fill 动作文本的敏感集合：
   - 原文；
   - `Uri.encodeQueryComponent` / `Uri.encodeComponent` 编码；
   - query component 以 `+` 表示空间的变体；
   - 去空/去重，按长度降序，组成单次 `RegExp(escape join('|'))`；
   - 对 finalUrl、finalTitle、每个 AX outline name 执行一次
     `replaceAll(pattern,'<redacted>')`（单次替换，避免短文本破坏 `<redacted>`
     标记），再裁剪/clip/写输出。
2. 测试：真实 browser_interact 成功用例页面 title=`Ada Lovelace`、AX 文本
   `saved Ada Lovelace` 时断言最终输出 `title: <redacted>`、
   `saved <redacted>`、且不含原文 `Ada Lovelace`；4/4 actions、审批一次、无
   workspace 写入等原断言保持。原审批摘要 `<redacted: 12 chars>` 与拒绝/
   bad selector/timeout/跨域测试保持。
3. 全量门禁/文档/commit。

## 3. 明确不做

- 不改变任何动作/校验/权限/审批/描述/schema；不新增依赖/存储/工具/prompt。
- 不声称覆盖页面任意衍生/变形/编码文本（如压缩/hash/JSON unicode 转义/
  其他编码），只对本次 fill 原文与常见 URL 编码形式直接脱敏；不隐藏页面本来
  独立显示的其他文本。
- 不修改 desktop_interact（value 不回显、审批/结果已脱敏）；不实现 screenshot。

## 4. 成本、风险与回滚

- R1 +0；运行时每次成功 browser_interact 最多为填充文本构造少量编码变体与
  一个 regex，仅匹配最终 URL/title/≤120 AX names（≤12000），输出仍≤12000；
  不增持久化/日志。
- 风险：过度脱敏（若填值是很短常见串，会替换输出中相同文本，页面信息变少）；
  按隐私优先接受；不改变实际页面状态/动作成功与否。只直接覆盖原文/常见编码，
  页面衍生文本可能仍非直接匹配；tools 输出仍为 untrusted observed data。
- 回滚：移除 redaction 集合/regex 与测试断言恢复 LH-97 输出；无数据迁移。

## 5. 交付结果/验证

- `observation_tools.dart`：成功结果路径新增 fill 文本敏感集合/单次 regex
  redaction 于 finalUrl/finalTitle/AX name。
- `controlled_input_tools_test.dart`：真实成功测试断言 title/saved 均为
  `<redacted>` 且输出不含 `Ada Lovelace`。
- 定向：`controlled_input_tools_test.dart -r expanded` 5 tests 全过。
- 全量：**321 测试**通过（domain45/contracts2/adapters216/UI33/app25）、
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.126。
- 本地提交（未 push/tag）：`<LH100_FEAT_HASH>` —
  `fix: redact filled text from browser interaction output`；随后
  `docs: close LH-100 browser output redaction batch`。

## 6. 未验证与后续

- 仅真实页面 title/AX 原文/常见 URL 编码规则；未构造 URL query 编码变体/
  衍生 hash 等真实 E2E（但代码覆盖编码变体）；未验证 macOS/Linux/真实模型
  质量 A/B；desktop/offscreen/完整 CUA/工程深化仍如前轮限制。
