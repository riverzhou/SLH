# LH-44 编程助手长程任务卡：code_implementation 实现定位

> 状态：**已完成（2026-12-20）**。承接多语言只读 LSP 导航（LH-22/LH-23）与
> `_codeNavigation` 公共路径；用户授权长程目标自动排期。本卡新增一个只读
> `code_implementation` 工具（真实 `textDocument/implementation`），定位接口/
> 抽象成员的实现或覆写目标，仍只读/hash/有界。

## 1. 目标

1. `language_server_client.dart` 增 `readImplementations`：capability
   `implementationProvider` + `textDocument/implementation`，复用
   `_withLanguageServerDocumentConnection` 的 initialize/didOpen/超时/清理与
   `_parseLspLocations`（Location/LocationLink/null）。
2. `_readOnlyTools` 增 `code_implementation`（readOnly、maxOutputChars 12000、schema
   `path/line/column` 必填 + `max_items` 1..100 + `timeout_ms` 1000..60000，同
   `code_definition`）；仅在 edit 模式工具面出现（与 definition/references 一致）。
3. `_codeNavigation` 加 `implementations` 分支，复用输入校验、canonical 路径、
   source SHA-256、目标 hashing、去重/截断/12000 输出裁剪；头部/Summary/空结果/
   错误标签按 implementations 输出，不回显绝对路径；不写文件/不改 observed hash。
4. **证据/收尾**：真实 Dart LSP fixture（Shape/Square/Circle + abstract method area）
   验证类/方法实现、none、max_items=1；ignored Go gopls fixture 验证接口→Dog/
   method→Dog.Speak；新增真实验证测试、全量门禁与文档。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-44.1 | client + tool + navigation branch | 真 textDocument/implementation；能力缺失 error；标签/摘要/空结果正确；readonly 不暴露 | **已完成** |
| LH-44.2 | 真实自动测试 | Dart Shape 类/area 方法范围、main none、max_items 截断；旧 definition/references/validation 保持 | **已完成** |
| LH-44.3 | 多语言真实验证 | ignored Go gopls：Speaker→Dog、Speak→Dog.Speak 有界 hashed targets | **已完成** |
| LH-44.4 | 收尾 | 任务卡/quality/README/AGENTS/roadmap/architecture、全量门禁、本地 commit、干净树 | **已完成** |

## 3. 明确不做

- 不改 `code_definition`/`code_references` 语义或其它工具；不应用 WorkspaceEdit/
  不写文件/不启动项目代码/不修改 `_observedHashes`；不新增依赖/ADR/schema 公共层。
- 不保证每个 LSP 都声明 `implementationProvider`：未声明按既有
  `requireCapability` 规则真实 error，不伪造空成功。

## 4. 成本/风险/回滚

- R1：新增 tool description 575 字符 + 4 个复用参数 schema；仅在既有编辑/观察模式
  的只读工具面多一个导航工具，减少模型在接口/抽象方法上猜实现位置的回合；无
  常驻 prompt 资产/新依赖。
- 风险：不同 LSP 的实现返回形式（Location/LocationLink/多目标）由既有
  `_parseLspLocations` 处理；Dart/Go 实测，其它内置/自定义 server 未逐一验证。
  回滚 revert feature commit，旧 definition/references 路径不受影响。

## 5. 交付结果

- **已落地**：`language_server_client.dart` 增只读 `readImplementations`
  （capability implementationProvider + textDocument/implementation，复用
  fresh document session/超时/清理/LocationLink 解析）；工具面新增
  `code_implementation`（readOnly、12000、path/line/column + max_items/timeout_ms）；
  `_codeNavigation` 增 implementations 分支，复用校验/canonical/SHA-256/去重/
  截断/安全输出，不写文件/不改 observed hash；头/Summary/空结果/error 标签正确。
  新 tool description 575 字符，无新依赖/ADR/schema 公共层。
- **证据**：`code_navigation_test.dart` 新增1测试→**233 测试**
  （domain38/contracts2/adapters149/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可）：真实 Dart LSP Shape 类 →
  `range=5:7-5:13`/`range=10:7-10:13`（2 shown of2）、abstract `area` →
  `range=7:10-7:14`/`range=12:10-12:14`；main → No implementations found；
  max_items=1 → 1 shown of2 + Truncated；无绝对路径/≤12000；validation
  测试含新工具（readonly 不含、edit 工具集含、缺路径/非法行列/非 Dart error
  一致）；旧 definition/references/超时测试通过。ignored `.local/lh44_probe/go`
  经 `.local/probe_code_implementation.dart` 真 gopls：Speaker line3 col6 →
  Dog range 7:6-7:9；Speak line4 col3 → Dog.Speak range 9:14-9:19，均 1 shown of1
  且带 hashes；fixture/探针未入库。
- **限制/未验证**：只真实测 Dart analyzer 与 Go gopls；其它内置/自定义 LSP 未
  声明 implementationProvider 时按确定性能力门 error，不伪造空成功；Windows
  实测；其它平台未测。
- **本地提交（未 push/tag）**：`ada028a` — `feat: add code_implementation LSP
  navigation`；本卡收尾文档另见随后 `docs: close LH-44 ...` 提交。
