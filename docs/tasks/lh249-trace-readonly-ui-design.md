# LH-249 编程助手长程任务卡：只读 trace 展示的安全设计评审（B）

> 状态：**设计评审完成（2026-12-21，仅文档）**。A 首切片 LH-248 已落地后转 B：
> 现有 domain 已有 `TraceReplaySummary`/`renderTraceMetadataReplay`/JSON CLI，
> UI 尚无 trace 入口。本轮只定义首切片边界与验收，不实现 UI/rotation/加密。

## 1. 现有能力与缺口

- 已有：显式 opt-in 的 `TraceMetadataRecorder`（无 raw prompt/工具结果）、
  Windows-first 文件导出、≤2000条/≤1MiB bounded reader、纯 domain
  `summarizeTraceMetadata`/`renderTraceMetadataReplay`（summaryOnly）/
  `TraceReplaySummary.toJson` 与独立只读 `bin/slh_trace.dart`（含 JSON/版本）。
- 缺口（roadmap）：没有 UI 查看器，没有 rotation/加密/签名/会话恢复/工具重演；
  本轮只处理 UI 展示的首个安全切片，明确不引入后台监听/自动上传/自动恢复。

## 2. 首切片建议（待实现）

- 数据流：用户显式选择一个本地 trace 文件（或由 composition-root 传入显式
  路径，具体文件选择器在实现轮决定）；app（composition root）用现有 bounded
  reader 读取/验证，将不可变、仅元数据的摘要与已清洗 timeline 文本/数据传给
  UI。`slh_ui` 不直接读文件/网络/secret，不导入 `dart:io`。
- UI 呈现：只读面板/对话框，显示 summary counts、provider/local token 分列、
  compression recorded values、partial/truncated 提示；若显示时间线，只显示
  domain 已清洗的不可信文本/转义内容，不作为 HTML/Markdown 指令执行；标注
  untrusted/read-only/partial（不等于完整会话），不提供重演/恢复/执行按钮。
- 安全边界：只接受显式文件；≤1MiB/≤2000记录/≤4KiB每记录，解析失败不展示
  原文/不崩溃；无自动扫目录/自动 refresh/网络上传/持久化新数据；不改捕获
  格式与现有 CLI；关闭时零新增 prompt/tool/后台。
- 验收：UI widget tests 覆盖 empty/partial/正常 counts/截断、无 IO import
  (architecture check)、真实生成 trace fixture 通过现有 domain reader/
  renderer 再显示；若需新文件选择权限/存储政策先写 ADR 并停下确认。

## 3. 后续风险/回滚

- rotation/加密/签名/removal/session recovery 涉及新文件生命周期、密钥和
  权限政策，不纳入本首切片；需要单独 ADR 与确认，不把“B 方向”当任意写入/
  删除/加密授权。
- 仅文档，无生产/测试/依赖改动；沿用 LH-248 全量通过基线（501 测试/
  format184/arch95）。回滚：移除本设计卡/quality 记录即回 LH-248。

## 4. 验证与提交

- 文档提交（未 push/tag）：`367b9c3` —
  `docs: design the read-only trace UI safety slice`；无生产/测试改动。
