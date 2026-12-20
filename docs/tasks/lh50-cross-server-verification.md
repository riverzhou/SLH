# LH-50 编程助手长程任务卡：新增 LSP 工具跨 server 真实验证

> 状态：**已完成（2026-12-20）**。承接 LH-44–LH-49 的
> implementation/typeDefinition/signatureHelp/callHierarchy/documentHighlight；
> 用户授权长程目标自动排期。本卡用真实 TypeScript language server 与 pyright
> 验证这些工具，记录能力差异并按 capability 门返回真实错误；不改产品代码行为。

## 1. 目标

1. 在 `multi_language_preset_servers_test.dart` 增两个真实 server 测试：
   - TypeScript：implementation Shape→Square、typeDefinition shape→Shape、
     signatureHelp add（active0/param0、参数 a/b）、callHierarchy 因
     `callHierarchyProvider` 未声明而 error、documentHighlights area 3 个 read。
   - Python pyright：implementation 因 `implementationProvider` 未声明而 error、
     typeDefinition 无结果明确消息、signatureHelp add 标签/参数、
     callHierarchy incoming add→use/call_site、documentHighlights area 1 个 read。
2. 记录跨 server 差异，确认现有工具在能力缺失时 fail-closed，不伪造空成功；
   不修改现有源代码/工具 schema/description（除非发现真实 bug）。
3. **证据/收尾**：全量真实 server 测试、format/analyze/architecture/Windows
   Release；更新 quality/README/AGENTS/roadmap/architecture、本地 commit、干净树。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-50.1 | TS/pyright 手探针 | 各工具真实结果与 capability 差异明确记录 | **已完成** |
| LH-50.2 | 两个真实回归测试 | TS/Python 新工具断言通过；不弱化旧测试 | **已完成** |
| LH-50.3 | 全量门禁/文档 | 241 测试、格式120、架构62、analyze/Windows Release；文档更新 | **已完成** |
| LH-50.4 | 提交收尾 | feature + close docs commit、干净树 | **已完成** |

## 3. 明确不做

- 不添加新 server/依赖/安装工具；不伪造 server 支持；不修改工具语义；不弱化
  capability 检查；不新增 prompt 资产/ADR；不开始 C4 输入等需确认能力。

## 4. 成本/风险/回滚

- R1：仅新增条件性真实 server 测试（无模型调用/0 tokens、无新依赖/常驻 prompt），
  用真实 TS/Python 防止新 LSP 工具在其它 server 上回归；测试在 server 不可用
  时跳过。
- 风险：测试运行稍慢（每个 test timeout 180s，实测约 3s）；TS/pyright 版本差异
  可能改变输出，断言使用稳定语义片段；回滚 revert 测试/文档提交，产品代码不变。

## 5. 交付结果

- **已落地**：仅新增2个真实 server 条件测试（`multi_language_preset_servers_test.dart`），
  产品代码/schema/description/依赖未变：
  - TypeScript：implementation Shape(line1 col11)→Square range5:7-5:13；
    typeDefinition shape(line19 col7)→Shape range1:11-1:16；signatureHelp
    add(line16 col14) active0/param0、签名/参数 a/b；callHierarchy 未声明能力
    → error `does not advertise callHierarchyProvider`；documentHighlights
    area(line2 col4) 3 个 read ranges 2:3-2:7、6:3-6:7、20:19-20:23。
  - Python pyright：implementation 未声明能力 → error；typeDefinition
    shape(line21 col7) → No type definition found；signatureHelp add(line18
    col16) 签名 `(a: int, b: int) -> int`、参数 a/b；callHierarchy add(line13
    col5)→use call_site18:12-18:15；documentHighlights area(line5 col9) read
    5:9-5:13。输出含 source/target sha256、无绝对路径。
- **证据**：新增2测试→**241 测试**（domain38/contracts2/adapters157/UI26/app18；
  格式120、架构62、analyze/Windows Release通过；0模型调用、无新pub依赖/许可）；
  旧真实 server 测试保持通过。未发现需修产品 bug；TS 缺 callHierarchy、pyright
  缺 implementation 为 server 能力差异，按 capability 门 fail-closed。手探针在
  ignored `.local/lh50_probe/{ts,py}`（未入库）。
- **限制/未验证**：Rust/其它自定义 server/其它平台仍未逐一验证；pyright
  typeDefinition 测试位置为空；server 版本/位置可能改变具体输出，断言只测稳定
  语义片段；无模型质量推断。
- **本地提交（未 push/tag）**：`094b297` — `test: verify newer LSP tools across
  servers`；本卡收尾文档另见随后 `docs: close LH-50 ...` 提交。
