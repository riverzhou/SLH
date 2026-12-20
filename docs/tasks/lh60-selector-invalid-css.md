# LH-60 编程助手长程任务卡：selector 非法 CSS 诊断

> 状态：**已完成（2026-12-20）**。承接 LH-58 的 selector 元素截图；用户授权
> 长程目标自动排期。本卡修复 `Runtime.evaluate` 对非法 CSS selector 的
> exceptionDetails 未检查、被误报成 no match 的问题，返回真实诊断且仍清理资源。

## 1. 目标

1. `_browserElementScreenshot` 在 `Runtime.evaluate` 响应中先检查
   `exceptionDetails`；若非 null，从 `exception.description` 或 `details.text`
   取描述（单行裁剪≤300），返回 `Invalid CSS selector "<selector>": <detail>`
   error；不再落入 `No element matched selector`。
2. 保持成功/#missing/full_page/冲突/清理语义不变；不改变 description（576）
   或 schema；不新增依赖/常驻 prompt。
3. **证据/收尾**：扩展现有真实 selector 测试：`selector:'['` →
   isError=true、含 `Invalid CSS selector "["`、不含 `No element matched`；
   旧 #box/#missing/conflict/full_page/viewport 断言保持；全量门禁/文档/commit。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-60.1 | exceptionDetails 诊断分支 | 非法 CSS→明确 error；无匹配仍旧消息；失败资源清理 | **已完成** |
| LH-60.2 | 真实 Chrome 回归 | selector '[' 诊断；旧 selector/fullpage/viewport 通过 | **已完成** |
| LH-60.3 | 全量门禁/文档 | 246 测试不变、格式120、架构62、analyze/Windows Release；文档更新 | **已完成** |
| LH-60.4 | 提交收尾 | feature + close docs commit、干净树 | **已完成** |

## 3. 明确不做

- 不做 selector 自动纠错/模糊匹配/CSS 编辑器；不改成功截图语义；不添加
  JavaScript 任意执行/页面控制；不新增依赖/ADR/常驻 prompt。

## 4. 成本/风险/回滚

- R1：仅错误路径代码与测试/文档；让模型区分 invalid selector 与 no match，
  避免反复试错；无常驻 prompt/依赖变化。
- 风险：描述文本随 Chrome/Edge 版本，测试只断稳定前缀/不匹配旧错误；失败
  仍清理 browser/profile/artifact；Windows 实测；回滚 revert commit。

## 5. 交付结果

- **已落地**：`_browserElementScreenshot` 在 `Runtime.evaluate` 后先检查
  `exceptionDetails`；从 `exception.description` 或 `details.text` 取描述
  （单行裁剪≤300），返回 `Invalid CSS selector ${jsonEncode(selector)}:
  <detail>`；不再落入 `No element matched selector`。description/schema/成功
  路径不变；失败仍清理 browser/profile/artifact；无新依赖。
- **证据**：扩展 `observation_tools_test.dart` 现有 selector 测试（测试数仍
  **246**：domain38/contracts2/adapters162/UI26/app18；格式120、架构62、
  analyze/Windows Release通过；0模型调用、无新pub依赖/许可；全量首跑通过）：
  `selector:'['` → isError=true、含 `Invalid CSS selector "["`、不含
  `No element matched`；旧 #box 300x120/#missing/conflict/full_page/viewport
  断言保持通过；无匹配仍 `No element matched selector`。
- **限制/未验证**：错误描述随 Chrome/Edge 版本变化，测试只断稳定前缀；只识别
  querySelector 抛出的异常，不做 selector 自动纠错；仅 Windows 实测。
- **本地提交（未 push/tag）**：`18c70d4` — `fix: diagnose invalid selector
  syntax in screenshots`；本卡收尾文档另见随后 `docs: close LH-60 ...` 提交。
