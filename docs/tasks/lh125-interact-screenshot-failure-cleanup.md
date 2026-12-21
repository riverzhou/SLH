# LH-125 编程助手长程任务卡：browser_interact 截图失败/超时临时 artifact 清理

> 状态：**已完成（2026-12-21）**。LH-119 的 `screenshot:true` 在抓图已写临时
> PNG 后若外层超时/异常返回失败，原实现可能留下未引用的 orphan artifact；
> 新回调登记截图路径，失败/超时立即清理；正常成功保留 artifact。

## 1. 问题与修复（`observation_tools.dart`，R1+0/无 schema/prompt/依赖）

- `_runApprovedBrowserInteract` 新增可选
  `void Function(String path)? onScreenshotSaved`；`_captureInteractScreenshot`
  成功（已写入并验证）后立即调用回调登记路径。
- `_browserInteract` 批准后 try 区：
  - `approvalFailed=false`、`pendingScreenshot`；`recordScreenshot(path)`：
    若已标记失败（晚到的抓图）立即删除；否则记录；
  - `markFailed()`：置 failed=true，清空记录并删除已登记 artifact（容错）；
  - `on TimeoutException` / `_ControlledInputException` / `_CdpError` /
    其他 Object 每个返回错误前先 markFailed()；
  - 成功返回不调用 markFailed，artifact 及结果 images 保持；
  - 如果内层失败先抛异常，外层对应 catch 清理；若 Future.timeout 已返回而
    内层稍后才完成抓图，回调看到 failed=true 直接删除该 path；
  - 清理仅删本次登记的 unique path，不扫描/不删其他 artifacts；删除失败忽略。
- 其他动作/审批/PNG 验证/大小/输出/依赖不变。

## 2. 测试/证据

- 原真实测试 `browser_interact captures an approved screenshot without fill
  actions` 重跑 passed：抓图成功路径仍存在 artifact、bytes/PNG/images 断言不变，
  证明成功回调登记不会误删。
- 失败/超时竞态未稳定构造真实用例；由状态审计覆盖（failed 后 late callback
  自删），不宣称完成真实故障注入测试。测试函数数量不变344。

## 3. 成本/风险/回滚

- R1+0；每批准调用新增小闭包/字符串登记；成功路径多一次回调赋值；失败路径
  文件删除；无新依赖/存储/权限。
- 回滚：移除 onScreenshotSaved/闭包与 markFailed 调用恢复 LH-124。

## 4. 交付结果/验证

- 生产：观察工具 browser_interact 截图失败/超时 cleanup。
- 测试：真实截图成功回归 passed；定向 format/analyze通过。
- 全量：**344 测试**通过（domain47/contracts2/adapters234/UI36/app25）、
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.152。
- 本地提交（未 push/tag）：`<LH125_FEAT_HASH>` —
  `fix: discard failed browser interaction screenshot artifacts`；随后
  `docs: close LH-125 screenshot failure cleanup batch`。

## 5. 未验证与后续

- 无真实故障注入/超时后截图晚到确定性测试；未改其他 artifact/平台/真实模型
  A/B；完整 CUA/工程深化待续。
