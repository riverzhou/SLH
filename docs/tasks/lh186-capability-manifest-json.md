# LH-186 编程助手长程任务卡：能力清单受限 JSON 文本解码与重复键拒绝

> 状态：**已完成（2026-12-21）**。在 LH-185 map-only decoder 上增加纯 domain
> `decodeCapabilityManifestJson`：64KiB/深度16/节点2000/repeat-key/Unicode边界，
> 再复用严格 Map decoder；仍无 file I/O/tool/gate/安装或执行。

## 1. 生产

- `capability_manifest_decoder.dart` 新增 `decodeCapabilityManifestJson(String)`：
  - source code units >65536或UTF-8 bytes >65536拒绝；
  - 自定义JSON形状扫描：深度>16、节点>2000拒绝；递归解析对象/数组/字符串/
    primitive；对象键 jsonDecode 后比较，重复（含 `\u` 等价别名）拒绝；嵌套
    fragment重复键同样拒绝；不完整/非法转义/尾部/错误root拒绝；
  - 形状通过后 `jsonDecode` + 严格 map decoder；解析/捕获错误不包含原文；
  - Map string字段新增unpaired UTF-16 surrogate拒绝（JSON `\uD800`也拒绝）。
- 仍纯domain，无IO/网络/插件执行/新tool/gate/依赖。format153→**154**（新增JSON
  test文件）、architecture81不变。

## 2. 测试

- 新6 domain tests：完整JSON、重复顶层/嵌套/转义别名、64KiB/深度/节点、
  畸形/错误根/尾随、unpaired surrogate JSON+Map、JSON numeric/bool严格类型。
- 初版嵌套重复键测试的 `replaceFirst` 模式未匹配空格导致未注入重复键，修复后
  全部domain核心decoder/json测试通过（13）。
- domain56→**62**，总测试383→**389**。

## 3. 成本/限制/回滚

- 默认无prompt/tool/测试外调用，不执行/安装；CPU/内存有界；R1 0。
- 仍未实现workspace只读文件/工具/gate/摘要输出、provenance/签名/卸载/真实插件；
  自定义扫描只用于重复键和形状边界，最终严格类型仍由jsonDecode+Map decoder裁决。
- 回滚删除JSON API/形状scanner/surrogate检查/新test/docs恢复LH-185。

## 4. 验证/提交

- 首次挂载真实servers完整adapters在`project_checks_test.dart`的run_check真实测试
  发生30s timeout并清理临时目录OS Error32（历史资源/时序类瞬时失败，非新domain
  断言）；完整adapters立即重试通过`01:12 +262`，UI`00:05 +38`、app`00:03 +25`、
  Windows Release成功。domain`+62`/contracts`+2`/format154/arch81/analyze通过。
- 本地提交（未push/tag）：`<LH186_FEAT_HASH>` —
  `feat: add bounded capability manifest JSON decoder`；随后docs收尾。
