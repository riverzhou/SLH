# LH-129 编程助手长程任务卡：domain 审批请求显示字段统一有界/单行校验

> 状态：**已完成（2026-12-21）**。LH-116/117/118/127/128 已在工具层约束 URL/
> 桌面字段/预检，本轮在 domain `SlhInputApprovalRequest` 构造器统一强制：
> toolName 合法标识、target/actions 非空、无 ASCII 控制字符、单字段/总计划长度
> 上限；防未来新 surface 或新调用者绕过 bounded/redacted 合同。

## 1. 修复（`slh_domain/lib/src/input/input_approval.dart`，R1+0/无新依赖/存储）

- 原：`actions = List.unmodifiable(actions)` 仅不可变，无显示字段边界强制。
- 新构造器在初始化后校验，非法同步抛 `ArgumentError`：
  - `toolName` 匹配 `^[A-Za-z_][A-Za-z0-9_]{0,63}$`；
  - `target` trim 非空、长度≤4096、拒绝 ASCII 控制字符(unit<0x20 或=0x7F)；
  - `actions` 1..32 项；每项 trim 非空、长度≤4096、拒绝 ASCII 控制字符；
    总字符≤16384；
  - 私有 `_hasControlCharacter` 代码 unit 判断，无原始控制字节；
  - `actions` 仍 List.unmodifiable；不改 handler/broker 审批状态机/generation/
    持久化/UI/CLI；不声称 machine 验证 redaction（只边界/单行）。
- 当前真实 browser_interact/desktop_interact/UI FakeGateway/CLI requests 全部在
  限内；现有工具层 URL/桌面 clamp 仍保留（纵深）。

## 2. 测试

- `slh_domain/test/input/input_approval_test.dart` 新
  `approval requests reject empty, control or unbounded display fields`：
  - 非法 cases throw ArgumentError：空/含空格 toolName；空/全空白/4097 chars/
    换行 target；空 actions；33 actions；空 action；含控制字符 action；
    4097 chars action；total>16384；
  - 合法边界：32 actions `press Tab` 接受、actions 不可变（add 抛
    UnsupportedError）。
- 定向 domain input_approval_test 5 tests全过；
  实际 UI `chat_controller_test.dart` 16 tests全过（Fake ApprovalGateway 的
  request 均通过 domain 构造器）。
- 新增1 test：domain47→48，总测试348→**349**；format145、架构75不变。

## 3. 成本/风险/回滚

- R1+0；每次构造请求检查字符串长度/control unit/actions loop（≤32）；无存储/
  网络/依赖。
- 行为变化：畸形/超长 request 以前可到达 surface，现在同步抛 ArgumentError；
  真实工具均前置校验/clamp 不受影响。回滚：移除构造器校验/helper/新测试恢复
  LH-128；无迁移。

## 4. 交付结果/验证

- 生产：domain `SlhInputApprovalRequest` 统一强制显示字段边界/单行/长度。
- 测试：新构造器拒绝/合法边界 + 依赖 UI 实际审批测试。
- 全量：**349 测试**通过（domain48/contracts2/adapters238/UI36/app25）、
  format145、架构75文件0违规、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.160；同时修正 AGENTS
  归档版本说明（归档仅至 LH-127）。
- 本地提交（未 push/tag）：`<LH129_FEAT_HASH>` —
  `fix: enforce bounded approval request display fields`；随后
  `docs: close LH-129 approval request domain bounds batch`。

## 5. 未验证与后续

- 不校验/不证明目标/动作的语义脱敏；真实敏感值仍由工具层 redaction 负责，
  redaction 正确性由既有工具测试证明；未做其他平台/真实模型 A/B；完整 CUA/
  工程深化待续。
