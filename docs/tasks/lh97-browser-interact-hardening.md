# LH-97 编程助手长程任务卡：browser_interact 验收边界加固

> 状态：**已完成（2026-12-21）**。沿用用户对 C4 的 C/AB 全部授权；仅扩展
> 浏览器切片测试，把 LH-95/96 的“输入替换、非法 selector、超时有界/清理”验收
> 从代码声明变成真实 headless 证据；不改生产代码/schema/prompt/R1/依赖。

## 1. 目标与改动

1. 测试页 `#name` 初始 `value="old"`；既有真实 `click #inc + fill #name=Ada
   Lovelace + press Tab + click #save` 仍得到 title=`Ada Lovelace`、
   AX=`saved Ada Lovelace`，证明 fill 的内部固定 Ctrl+A 真正替换旧文本
   （不是仅向空 input 追加）。
2. 新真实浏览器测试 `browser_interact rejects bad selectors and bounds a hung
   page`：
   - 非法 CSS selector `#bad[`（随后还有 press Tab）→ isError、输出
     `browser_interact failed`/`page evaluation raised an exception`、不含
     `completed`；后续动作未执行；
   - 合法但不存在的 `#missing` → isError、`selector matched no element`；
   - 页面按钮 `#hang` 的 onclick 为 `while(true){}`；调用 `timeout_ms:1000`
     点击 #hang → 1s 总额超时返回 isError、文本
     `browser_interact timed out after 1000ms` / `temporary browser was closed`，
     实测耗时 <8s（不挂死）；finally 清 CDP/socket/进程/profile。
3. 跨域测试页面改为最小专用 `Leave test` 页（单一 #leave 链接）以消除
   页面布局变化对点击坐标的耦合；仍断言 `stopped after action 1/2`、离开
   approved origin、剩余动作未执行、不输出 final URL（拒绝/无审批/敏感计划
   既有测试保持）。
4. 全量门禁/文档/commit。

## 2. 明确不做

- 不修改 browser_interact 实现/限额/描述/schema/v11；不改变审批/权限/脱敏/
  跨域策略；不新增依赖/存储/prompt。
- 不声称 timeout 测试覆盖任意 CDP/浏览器挂死场景；仅真实 `while(true)` 页面
  主线程阻塞下 1s 预算返回并清理的本机 Chrome/Edge 行为；不模拟 OS 进程
  kill 失败/磁盘锁 profile 等极端。
- 不加 screenshot/新动作/新平台；不改 desktop_interact 代码或限制说明。

## 3. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-97.1 | fill 替换旧文本证据 | 测试页初始 old，fill 后最终 title/AX 为 Ada Lovelace/saved Ada Lovelace | **已完成** |
| LH-97.2 | 非法/缺失 selector 与 1s timeout | 两 selector 错误明确/后续未执行；hang 页 1s 超时且 <8s 返回/说明清理 | **已完成** |
| LH-97.3 | 全量门禁/文档 | 320 测试（adapters215）、format143、arch74、analyze/Windows Release；quality §4.123 | **已完成** |

## 4. 成本、风险、回滚

- R1 +0：仅测试/文档；无生产改动，无新工具/schema/prompt/依赖。
- 测试成本：新增一个真实浏览器 test，约3s（全文件本次约5s）；页面 hang 在
  临时 headless 内，isolate/进程由 timeout/finally 清理；跨域页简化减少对
  布局坐标的偶然依赖。无真实 secret/endpoint/工作区写入。
- 回滚：删除新增测试/恢复到原测试页即可，不影响生产行为。

## 5. 交付结果/验证

- `controlled_input_tools_test.dart`：测试页 input 初始 old/新 #hang 按钮、
  新 timeout/selector 测试、专用跨域页。
- 定向：`dart test test/code/controlled_input_tools_test.dart -r expanded`
  5 tests 全过。
- 全量：**320 测试**通过（domain45/contracts2/adapters215/UI33/app25）、
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功；无新依赖。
- 文档：README/AGENTS/roadmap/architecture/quality §4.123。
- 本地提交（未 push/tag）：`<LH97_FEAT_HASH>` —
  `test: harden approved browser interaction acceptance cases`；随后
  `docs: close LH-97 browser interaction hardening batch`。

## 6. 未验证与后续

- 仅本机 Windows Chrome/Edge；未验证 macOS/Linux 浏览器、真实模型审批对话
  质量 A/B、所有 CDP 异常/timeout 类型；desktop_interact 的密码/只读/disabled
  等真实控件 fixture 仍未补（前轮已列限制）；C4 完整 E2E/跨平台证据与后续
  工程深化待继续。
