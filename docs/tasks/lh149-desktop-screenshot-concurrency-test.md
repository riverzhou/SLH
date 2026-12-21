# LH-149 编程助手长程任务卡：desktop_screenshot 四并发 artifact 唯一性回归

> 状态：**已完成（2026-12-21）**。仅测试/文档（生产/R1/schema/依赖不变）：
> LH-144 `window_<stamp>_<pid>_<Random.secure32bit>.png`命名需在并发调用下唯一；
> 新增真实4并发 desktop_screenshot验证临时文件各自有效且不覆盖。

## 1. 新测试

`desktop_input_tools_test.dart` 新真实 Windows test
`concurrent desktop screenshots retain four distinct temp artifacts`：
- 启动真实Win32 probe；createObservationTools找desktop_screenshot；
- `Future.wait([for i4 screenshot.call(hwnd)])` 四并发真实调用；
- 每个result success；解析artifact path；tearDown删各artifact；
- 每文件存在、前8字节PNG signature；paths集合长度==4；所有路径含window_且
  .png后缀；定向passed。
- 新增1 test：adapters249→**250**，总测试363→**364**；format148、架构77不变。

## 2. 成本/风险/回滚

- 仅测试/文档；无生产/依赖/权限/存储变化；真实临时artifact成功保留但tearDown
  清理；并发路径命名依赖已存在Random.secure nonce设计。
- 回滚删除新test/taskcard/文档恢复LH-147。

## 3. 交付结果/验证

- 新并发回归通过：4个真实桌面截图路径互异且PNG有效。
- 全量：**364 测试**通过（domain49/contracts2/adapters250/UI38/app25）、
  format148、架构77文件0违规、`flutter analyze` 无问题、Windows Release 成功。
- 文档：README/AGENTS/roadmap/architecture/quality §4.185。
- 本地提交（未 push/tag）：`<LH149_FEAT_HASH>` —
  `test: verify concurrent desktop screenshot artifacts are unique`；随后
  `docs: close LH-149 desktop screenshot concurrency batch`。

## 4. 未验证与后续

- 仅单机并发4次自建probe；未跨进程/长时间压力/真实第三方/高DPI/多屏/其它平台/
  真实模型A/B；不恢复未验证scroll；Windows-first CUA/工程深化待续。
