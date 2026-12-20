# LH-117 编程助手长程任务卡：只读浏览器观察工具 URL 边界一致化

> 状态：**已完成（2026-12-21）**。延续 LH-116，把 URL ≤2048 字符/无 ASCII
> 控制字符与 schema maxLength 应用到另外四个只读浏览器观察工具，统一共享
> `_hasAsciiControl` helper，避免超长/换行 URL 进入 headless 启动/错误输出。

## 1. 改动（生产 + 测试）

- `observation_tools.dart`：
  - 新增共享 `bool _hasAsciiControl(String value)` =
    `RegExp(r'[\u0000-\u001F\u007F]').hasMatch(value)`；
  - `browser_snapshot` / `browser_diagnostics` / `browser_screenshot` /
    `browser_accessibility_tree` 的 URL 校验：
    - 原 `Uri.tryParse(rawUrl.trim())` → 对 trim 后 URL 先检查 >2048 或
      `_hasAsciiControl`，返回
      `url must be at most 2048 characters without ASCII control characters.`；
    - 通过后才进行现有 http/https/host 校验；原错误文案/观察/启动语义不变；
  - 上述4个工具的 schema url 增加 `maxLength:2048`（description不变）；
  - browser_interact 已有同边界/单行 schema，保留其原具体错误文案。
- `observation_tools_test.dart` 新测试
  `browser observation tools reject oversized or control-character URLs`：
  遍历4工具；各用 2048+ 个 a 的 URL 与含换行 URL 调用 → isError、含
  `url must be at most 2048 characters`；并断言各 spec schema url.maxLength=2048。
  校验发生在浏览器启动前，无 HTTP/进程启动。

## 2. 明确不做

- 不改浏览器实际观察行为、DOM/AX/PNG 预算/超时/同意 gate/依赖/权限；
  不改 desktop 工具；无新 prompt 资产。
- 不声称做真实 UI 超长 URL 布局/其他平台/真实模型质量 A/B。

## 3. 成本/风险/回滚

- R1：4个只读工具 schema 各增 maxLength 约17字节（gate 开启才注入；默认关）；
  无新依赖/存储；正常 URL≤2048 无控制字符行为不变；超长/换行 pre-launch 拒绝。
- 回滚：移除 helper/4处校验/4 schema maxLength/新测试恢复 LH-116。

## 4. 交付结果/验证

- 生产：4个只读浏览器观察工具 URL 边界与 schema maxLength；共享 helper。
- 测试：新遍历4工具 URL 超长/换行测试 passed。
- 全量：**337 测试**通过（domain47/contracts2/adapters227/UI36/app25）、
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功；无新依赖。
- 文档：README/AGENTS/roadmap/architecture/quality §4.143。
- 本地提交（未 push/tag）：`<LH117_FEAT_HASH>` —
  `fix: bound URLs for read-only browser observation tools`；随后
  `docs: close LH-117 observation URL bounds batch`。

## 5. 未验证与后续

- 仅 URL 输入界限一致化；未改其它观察工具参数/其他平台；完整 CUA/工程深化待续。
