# LH-101 编程助手长程任务卡：browser_interact URL 查询编码脱敏真实 E2E

> 状态：**已完成（2026-12-21）**。仅新增测试/文档；补上 LH-100 明确列为未验证的
> “URL 查询编码变体真实 E2E”，不改生产实现/schema/prompt/R1/依赖。

## 1. 目标与改动

1. 新常量 `_searchPage`：真实同源 GET 表单 `#q` + submit 按钮 `#go`，
   action `/search` method=get。
2. 新真实 headless 测试 `browser_interact redacts filled text from same-origin
   results URL and page`：
   - 本地 HttpServer：根路径返回上述表单；`/search` 记录
     `request.uri.queryParameters['q']` 并返回 title `Results for <q>` 与正文
     `<p>results for <q></p>`；
   - broker 批准；browser_interact：fill `#q` = `Ada Lovelace` + click `#go`；
   - 断言 isError=false、服务端收到解码后的 `Ada Lovelace`（证明真实填写并提交，
     脱敏未阻断动作）；
   - final URL `.../search?q=<redacted>`（覆盖浏览器实际编码的 `+`/`%20` 变体）；
   - title `Results for <redacted>` 与 AX `results for <redacted>`；
   - 输出不含 `Ada Lovelace`/`Ada+Lovelace`/`Ada%20Lovelace`；
   - 2/2 actions、per-call approval；无 workspace 写入（原测试套件基础）。
3. 原 fill 替换、非法 selector、1s timeout、拒绝/无 surface、敏感计划、跨域停止
   等 5 tests 保持；全量门禁/文档/commit。

## 2. 明确不做

- 不改变生产 redaction/动作/审批/描述/schema/prompt/依赖（R1+0）。
- 不覆盖 hash/压缩/JSON unicode 转义等衍生/变形文本；只验证浏览器实际产生的
  同源查询 `+` 或 `%20` 编码与页面 title/AX 原文反射。
- 不新增截图/真实模型质量 A/B/其他平台/真实第三方网站（仅本机临时 HTTP）。

## 3. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-101.1 | 同源表单真实 E2E | 服务端收到 Ada Lovelace；URL/title/AX 均 `<redacted>` 且无原文/编码变体 | **已完成** |
| LH-101.2 | 全量门禁/文档 | 322 测试（adapters217）、format143、arch74、analyze/Windows Release；quality §4.127 | **已完成** |

## 4. 成本、风险与回滚

- R1 +0；仅测试/文档/无新工具/依赖/权限/存储。
- 测试成本：新增一个真实 browser test 约2s（定向文件共6s）；本地 loopback
  HTTP 临时 server/临时 headless profile，finally 清理；无真实 secret/外网。
- 回滚：移除新页面常量/test/文档即恢复；生产无改动。

## 5. 交付结果/验证

- `controlled_input_tools_test.dart`：新 `_searchPage` 与新测试。
- 定向：`controlled_input_tools_test.dart -r expanded` 6 tests 全过。
- 全量：**322 测试**通过（domain45/contracts2/adapters217/UI33/app25）、
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.127。
- 本地提交（未 push/tag）：`<LH101_FEAT_HASH>` —
  `test: cover URL-encoded redaction after browser fill`
  （实际提交信息见 close 前）；随后 `docs: close LH-101 query redaction batch`。

## 6. 未验证与后续

- 仅本机 Windows Chrome/Edge 的 `Ada Lovelace` 查询 `+`/`%20` 编码与页面反射；
  hash/压缩/其他编码/其他平台/真实模型质量 A/B 仍未覆盖；desktop/offscreen/
  完整 CUA/工程深化待续。
