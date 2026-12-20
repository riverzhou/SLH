# LH-94 编程助手长程任务卡：Cobertura XML 边界与 BOM 回归

> 状态：**已完成（2026-12-21）**。本轮沿用编程助手长程目标授权；仅新增测试
> 断言，验证 Cobertura XML 的 BOM/属性顺序/单引号/注释/PI 路径，不改生产代码。

## 1. 目标

LH-93 增加 Cobertura XML 后，README 写“五种格式均兼容 UTF-8 BOM”，但 BOM 测试
只覆盖 LCOV/Go/Python/Istanbul 四种，未包含 Cobertura。另 XML 扫描器的单引号、
属性顺序、注释/PI 跳过边界未有直接测试。补足：

1. `coverage_summary accepts UTF-8 BOM on every supported report format` 的
   cases 追加第 5 个 `coverage.xml`：`\ufeff<?xml version="1.0"?><coverage><class
   filename="a.py"><line number="1" hits="1"/></class></coverage>`，断言成功且
   header 为 `Cobertura XML coverage summary`、报告 bytes 不变。
2. 既有非法输入测试在 `&amp;` 成功用例后追加合法 XML 边界报告：无 DOCTYPE，
   含 XML declaration 单引号、注释中的伪 coverage/class、PI 中的伪 data、
   `<line hits='1' number='1'/>`（属性逆序、单引号）、
   `<line number='2' hits='0' condition-coverage='50% (0/2)'/>`；断言成功、
   `files: 1`、`- lib/a.py: lines 1/2 (50.0%), branches 0/2 (0.0%);
   uncovered_lines=2`。
3. 不新增/修改生产代码、schema、description、依赖；全量门禁/文档/commit。

## 2. 明确不做

- 不改变 XML parser/collector/输出/预算/描述/R1；不改变其它 coverage 格式。
- 不实现 CDATA 内 coverage 数据（CDATA 仅跳过，不解析为标签）；本轮加入 PI
  `<?inside ignored? data?>` 只验证跳过，不把 PI 当数据。
- 不引入通用 XML 测试套件/新 fixture 文件/依赖；不声称覆盖所有 XML 实现。

## 3. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-94.1 | 五格式 BOM cases 加 Cobertura XML | UTF-8 BOM XML 成功，report bytes 不变，所有格式 cases 都过 | **已完成** |
| LH-94.2 | XML 单引号/属性顺序/注释/PI 边界 | 伪注释/PI 被跳过，真实 class 行/分支 counts 正确，line1/2、branch0/2、uncovered2 | **已完成** |
| LH-94.3 | 全量门禁/文档/commit | 302 测试（adapters205）、格式136、架构72、analyze/Release；quality §4.120 | **已完成** |

## 4. 成本、风险与回滚

- R1 +0：无生产/description/schema/prompt/依赖变化；只扩展既有测试。
- 测试风险：合成 XML 是合法 Cobertura 精简报告，覆盖 BOM/扫描器边界，不代表
  真实工具的所有输出；无真实外部/网络/文件写（仅临时报告文件）。
- 回滚：移除新增 cases/断言即可，不影响生产行为。

## 5. 交付结果

- `coverage_summary_test.dart` BOM 测试追加 coverage.xml case；
  非法输入测试追加 comment/PI/single-quote/attribute-order 合法 XML 边界。
- 6 个 coverage 测试全部通过；真实 Go/Python/Cobertura 测试保持。
- 全量门禁：**302 测试通过**（domain43/contracts2/adapters205/UI29/app23）、
  格式136、架构72、`flutter analyze` 无问题、Windows Release 成功；无新依赖。
- 文档：README/AGENTS/roadmap/architecture/quality §4.120。
- 本地提交（未 push/tag）：`<LH94_FEAT_HASH>` —
  `test: cover Cobertura BOM and XML scanner edges`；随后
  `docs: close LH-94 Cobertura edge test batch`。

## 6. 未验证与后续

- 仅测试合成边界/真实 Python coverage XML；未验证其他 Cobertura 实现或通用 XML
  合法性；CDATA 内容仍被跳过，不解析其中标签；C4 受控输入仍等待用户确认。
