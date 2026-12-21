# LH-124 编程助手长程任务卡：只读浏览器截图 artifact 文件名并发唯一化

> 状态：**已完成（2026-12-21）**。只读 browser_screenshot 三条保存路径原
> `screenshot[_element|_full]_<utc stamp>_<pid>.png` 仅时间+pid，并发同微秒
> 可能互相覆盖（先前 LH-103/105/106/107 同类命名碰撞加固的剩余位置）；
> 加 Random.secure 32bit nonce 并新增4并发真实截图互异测试。

## 1. 修复（`observation_tools.dart`，R1+0/无 schema/prompt/依赖变化）

- `_browserScreenshot` normal 路径：
  `screenshot_<stamp>_<pid>_<Random.secure().nextInt(0x100000000)>.png`
- element 路径：`screenshot_element_<stamp>_<pid>_<nonce>.png`
- full_page 路径：`screenshot_full_<stamp>_<pid>_<nonce>.png`
- 其他临时目录/PNG校验/大小/输出/保留 artifact/失败清理逻辑不变；
  文件名仍仅 ASCII 安全字符与 `.png` 后缀。
- 同时复用已有 `dart:math` Random；不新增依赖/持久化/权限。

## 2. 测试

- `observation_tools_test.dart` 新真实测试
  `concurrent browser screenshots retain distinct artifacts`：
  本地 HTTP 页面 + 真实 browser_screenshot；`Future.wait` 4个并发 normal
  截图（width360,height240，url带i=0..3）；断言每个 result 非错误、输出
  screenshot 路径文件存在、basename 匹配
  `^screenshot_.+_\d+_\d+\.png$`、四个路径集合长度4；addTearDown 删除本测试
  产生的4个临时文件。定向测试 passed。
- 原 normal/full_page/element/PNG/尺寸/大小预算/超时/URL bounds 测试保持。

## 3. 成本/风险/回滚

- R1+0；每次截图多一次 Random.secure 32bit 调用；无新存储/网络/生产依赖。
- 文件名单调 grow；旧产物/解析只依赖 `screenshot: path` 返回文本，无依赖旧名
  的测试/调用者；碰撞真实复现受时间分辨率影响，未声称稳定复现旧竞态，
  按命名审计 + 并发唯一性属性测试加固。
- 回滚：恢复三条文件名移除 nonce/移除新测试，恢复 LH-123。

## 4. 交付结果/验证

- 生产：browser_screenshot 三路径 artifact 名加安全 nonce。
- 测试：4并发真实截图测试 passed；定向 format/analyze通过。
- 全量：**344 测试**通过（domain47/contracts2/adapters234/UI36/app25）、
  format143、arch74、`flutter analyze` 无问题、Windows Release 成功；无新依赖。
- 文档：README/AGENTS/roadmap/architecture/quality §4.151。
- 本地提交（未 push/tag）：`<LH124_FEAT_HASH>` —
  `fix: add nonces to read-only screenshot artifact names`；随后
  `docs: close LH-124 screenshot artifact nonce batch`。

## 5. 未验证与后续

- 仅只读 browser_screenshot 三路径；interact screenshot 在 LH-119 已有 nonce；
  未做其他运行产物全面命名审计/跨进程压力/其他平台/真实模型 A/B；完整 CUA/
  工程深化待续。
