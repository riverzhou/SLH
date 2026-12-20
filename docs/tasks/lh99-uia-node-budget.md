# LH-99 编程助手长程任务卡：UIA desktop_interact 节点预算真实有界修复

> 状态：**已完成（2026-12-21）**。本项目已获 C4 C/AB 全部授权；本轮修复
> LH-96 UIA selector lookup 的节点预算计数漏洞，使 maxNodes 真正限制被访问
> 的 UIA 元素数，避免深层/宽树越界遍历；无新工具/schema/prompt/依赖。

## 1. 问题与根因

- `_Win32UiaSession.lookup` 在 LH-96/LH-98 中只在 `item.depth < maxDepth`
  分支 `maxNodes -= 1`；到达 `maxDepth` 的叶节点不扣减预算。因此当
  `maxDepth` 较浅/树较宽时，可访问远超 `maxNodes` 的元素并继续匹配；返回的
  `Win32UiaLookup.truncated` 仅由深度截断 or 子节点数量触发，调用方不能依赖
  “节点预算严格”。`Win32UiaLookup` 文档与桌面工具声明“depth≤10/nodes≤500”
  需真实成立。
- 同时发现原实现子节点列表一次性收集无上限且按 maxNodes 粗略释放；
  修复需保证 COM 引用生命周期正确（先取 next sibling，再释放被丢弃 child）。

## 2. 修复

1. `_Win32UiaSession.lookup` 新增 `visited`：
   - 每次循环先检查 `visited >= maxNodes` → `truncated=true; break`；
   - 弹出并访问每个节点（不区分深度）时 `visited++`；
   - 子节点收集时计算 `childBudget = maxNodes - visited`，仅保留至多预算内
     的 child descriptors；其余 child 先 `_treeWalkerChild(6, child, nextOut)`
     取得下一个 sibling，再 `_releaseObject(child)`，并设 `truncated=true`；
   - 预算内 children 逆序压栈；循环结束释放栈中未访问 children（root 不重复释）。
   - 原有 root/匹配 child 所有权与 `dispose` Release 规则保持。
2. 测试：在既有真实 `desktop_interact performs real approved UIA...` 中获取
   探针 hwnd 后直接调用平台
   `findWin32UiaTargets(hwnd,name:'Disabled action',controlType:'Button',
   maxDepth:1,maxNodes:3)`：
   - 断言 `lookup.truncated == true`；
   - 断言 `lookup.matches.isEmpty`（Disabled action 在树较后位置；旧实现会
     遍历全部 depth1 子节点并错误匹配，新实现访问至预算3即停止）。
   - 该断言不新增/不减少测试函数数量；原真实 Invoke/ValuePattern、拒绝/
     allowlist/歧义/缺失、敏感/只读/禁用测试保持。
3. 全量门禁/文档/commit。

## 3. 明确不做

- 不改变 maxDepth/maxNodes 默认 `10/500`、不改变 selector AND/唯一性/审批/
  UIA pattern/文本脱敏/平台 FFI 窄例外；不新增可调预算参数/工具/schema/依赖。
- 不宣称该测试覆盖所有宽树/深层树；用一个真实探针窗口的真实子节点顺序验证
  预算边界，旧实现的漏洞由新增断言可复现；无 offscreen/自定义 provider 新证据。
- 不改变 browser_interact/LH-95/96/97/98 其它行为。

## 4. 成本、风险与回滚

- R1 +0；不新增依赖/存储/权限/prompt。运行时仅多一个整数 visited 与
  childBudget 判定；遍历上限严格后复杂窗口可能更容易返回 truncated（安全
  fail-closed），不会越界执行；COM 引用修复避免 UAF。
- 观察：开发中第一版修复曾在取 next sibling 前释放超预算 child，定向测试
  Windows isolate 崩溃（ExceptionCode=-1073741819，stack 指向
  `_treeWalkerChild`/lookup）。随后改为先取 next、后释放；定向 5 tests 通过。
  记录此事件不隐藏，不宣称过程中零崩溃。
- 回滚：回退 visited/childBudget 改为旧 maxNodes 扣减即恢复 LH-96 行为，但不建议
  因预算漏洞；无数据/存储迁移。

## 5. 交付结果/验证

- 变更：`packages/slh_adapters/lib/src/platform/win32_desktop.dart` lookup；
  `packages/slh_adapters/test/code/desktop_input_tools_test.dart` 预算断言。
- 定向：`desktop_input_tools_test.dart -r expanded` 5 tests 通过。
- 全量：**321 测试**通过（domain45/contracts2/adapters216/UI33/app25）、
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功；无新依赖。
- 文档：README/AGENTS/roadmap/architecture/quality §4.125。
- 本地提交（未 push/tag）：`<LH99_FEAT_HASH>` —
  `fix: enforce UIA lookup node budget`；随后
  `docs: close LH-99 UIA node budget batch`。

## 6. 未验证与后续

- 仅真实 Win32 标准探针 Budget 3/depth1；未枚举和计数实际 visited（通过
  无匹配结果间接证明未访问后部 Disabled action），未做 500+ 宽树压力测试；
  UIA 超时/第三方 provider/offscreen/跨平台/真实模型质量仍如 LH-96/98 限制；
  完整 CUA/工程深化待续。
