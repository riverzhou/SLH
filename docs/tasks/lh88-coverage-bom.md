# LH-88 编程助手长程任务卡：coverage_summary UTF-8 BOM 健壮性修复

> 状态：**已完成（2026-12-21）**。本轮沿用编程助手长程目标授权；修复只读覆盖率
> 工具对带 UTF-8 BOM 报告的分派/解析失败，仍不新增能力/依赖/权限。

## 1. 问题与根因

已支持四种覆盖率报告（LCOV/Go coverprofile/coverage.py JSON/Istanbul
coverage-final.json）。部分 Windows 工具/编辑器会写出带 UTF-8 BOM（U+FEFF）的
文本文件。原 `coverageSummary` 直接把解码后的文本用于：

- `firstNonEmpty` 的首字符格式分派（JSON `{`/`[`、Go `mode:`）；
- JSON `jsonDecode(text)`；
- 各 parser 的文本输入。

因此带 BOM 的 Go/JSON 报告会在分派或 JSON decode 阶段被误判为 LCOV/非法 JSON
而拒绝（LCOV parser 自己会剥 BOM，但其它格式不完整）。这是真实格式兼容性缺陷；
应在共享入口统一剥离单个前导 BOM，而不是在每个 parser 里分别猜。

## 2. 最小修复

`workspace_read_only_tools.dart` 的 `coverageSummary`：

- `utf8.decode(bytes)` 先保留为 `decodedText`；
- 若 `decodedText.startsWith('\ufeff')`，则 `text = decodedText.substring(1)`；
- 后续 Go/JSON/LCOV 分派与 parser 全部使用已剥 BOM 的 `text`。

不做其它格式/字段放宽；保留报告 ≤2MiB、UTF-8 严格解码（BOM 之后仍须合法 UTF-8）、
路径 containment、max_files/12000/所有 fail-closed 校验。无新工具/schema/依赖/
prompt，description 不变（R1 +0）。

## 3. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-88.1 | 共享入口剥离单个 UTF-8 BOM | 仅前导 U+FEFF 被剥一次；无 BOM/其他内容/格式边界不变 | **已完成** |
| LH-88.2 | 四种格式 BOM 回归 | 每种格式带 BOM 成功且报告字节不变；无 BOM 旧测试保持 | **已完成** |
| LH-88.3 | 全量门禁/文档/commit | 300 测试、格式135、架构71、analyze/Windows Release；文档与 quality §4.114 | **已完成** |

## 4. 成本、风险与回滚

- R1：description/schema 不变（+0）；无新工具/依赖/prompt。只改共享解码后一行
  `final text = ...` 与解码变量名；收益是 BOM 报告不再被错误拒绝。
- 风险：剥离一个前导 BOM 是格式声明而非内容；不会把非 BOM 内容误删；BOM 之后
  若含 JSON/Go/LCOV 非法内容仍按原 parser fail-closed；不影响字节 SHA-256（仍
  哈希原始文件 bytes）。
- 回滚：恢复 `text = utf8.decode(bytes)` 即回退；BOM 测试与文档同步移除。

## 5. 交付结果

- `workspace_read_only_tools.dart`：`decodedText` → 条件 `substring(1)` 得到共享
  `text`；此前 Go `firstNonEmpty`/JSON 首字符分派失败即修复；LCOV 仍工作。
- `coverage_summary_test.dart` 新增 1 个测试：
  `coverage_summary accepts UTF-8 BOM on every supported report format`。对四个
  临时报告分别前置 `\ufeff`：LCOV、Go、coverage.py JSON、Istanbul JSON；
  断言 `isError=false` 且各自 header 出现（`LCOV coverage summary`、`Go
  coverage summary`、`Python coverage.py JSON summary`、`Istanbul coverage
  JSON summary`），报告原始 bytes 不变。原 6 个 coverage 测试保持通过。
- 全量门禁：**300 测试通过**（domain43/contracts2/adapters203/UI29/app23）、
  格式135、架构71、`flutter analyze` 无问题、Windows Release 成功；无新依赖。
- 文档：README/AGENTS/roadmap/architecture/quality §4.114。
- 本地提交（未 push/tag）：`<LH88_FEAT_HASH>` —
  `fix: accept UTF-8 BOM in coverage reports`；随后
  `docs: close LH-88 coverage BOM batch`。

## 6. 未验证与后续

- 仅验证单个 UTF-8 BOM；UTF-16/UTF-32 BOM、多个 BOM、BOM 出现在正文中间仍按
  非法格式拒绝（不声称支持）。
- 未改变真实 Go/coverage.py 生成器行为；BOM fixture 是手工加在真实格式文本前。
  未验证其他平台；C4 受控输入仍等待用户确认。
