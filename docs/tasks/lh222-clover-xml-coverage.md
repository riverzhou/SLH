# LH-222 编程助手长程任务卡：coverage_summary 只读 Clover XML

> 状态：**已完成（2026-12-21）**。根据 PHPUnit/php-code-coverage 当前
> Clover.php 生成格式（`coverage/generated` → `project` → `file name` →
> `line type=stmt|method|cond count` + 文件级 `metrics conditionals/
> coveredconditionals`），新增无依赖 Clover 解析器；行覆盖只按 `type=stmt`
> 行、分支用文件级 metrics。沿用只读/8MiB/路径/脱敏/12000字节输出边界。

## 1. 目标与范围

- 新 `coverage_clover_xml.dart`（无外部依赖）`parseCloverXml`：安全扫描 XML
  （拒绝 DTD/DOCTYPE/未知实体/重复属性/错配标签/嵌套>64），要求 coverage
  根与 project 内 file（name/path 非空），file 内 `type=stmt` 的 `num≥1`、
  `count≥0` 计 statements；重复 num/负值/未知 type 拒绝；`type=method`/`cond`
  不充作语句行计数（PHPUnit Clover 的 method 行为方法元数据）。文件级
  `metrics conditionals/coveredconditionals` 非负且 hit≤found 时作分支
  found/hit；缺失两者默认0/0；畸形拒绝。按 file `name`/`path` 映射工作区
  相对路径或受控 outside 标签；不打开引用源文件。
- `workspace_read_only_tools.dart` coverage_summary XML 路由：根 `report` 仍
  JaCoCo；根 `coverage` 先沿用既有 Cobertura parser。Cobertura 失败时尝试
  Clover；Clover 成功则输出 `Clover XML coverage summary (read-only;...)`、
  `format: clover XML`、files/line+branch coverage、按最差行覆盖排序、
  max_files、uncovered_lines≤12样例/截断、hash/报告路径、12000字符输出；
  Clover 也失败时若文本出现 project 标签（错误归类）返回 `Invalid Clover XML
  report: ...`，否则返回原 `Invalid Cobertura XML report: ...` 保持现有错误
  合同。Tool schema 描述/README 同步。无新依赖/pubspec/工具/权限/存储/prompt；
  Cobertura/JaCoCo 成功路径/既有错误回归不变。
- 外部设计参考（仅离线阅读，不复制代码、不新增依赖）：
  <https://raw.githubusercontent.com/sebastianbergmann/php-code-coverage/main/src/Report/Clover.php>
  2026-12-21 读取；其当前格式为 file `name` 属性、stmt/method line count、
  file metrics 的 conditionals/coveredconditionals。

## 2. 测试与真实证据

- `coverage_summary_test.dart` 增2 tests（adapters295→297、总481→**483**）：
  1) Clover fixture（XML declaration、coverage→project→两 file，一个在 package
     下；含 method line 与 stmt 3行[2 covered/1 uncovered]，file metrics
     conditionals2/covered1；第二 file stmt 1 uncovered、branch0）：结果
     files2、line2/4(50.0%)、branch1/2(50.0%)、src/Sub/Bar.php 最差
     lines0/1 uncovered_lines=3、src/Foo.php lines2/3 branches1/2
     uncovered_lines=14、report/hash/format clover XML、bytes unchanged；
     注释里 decoy `<report>` 不影响路由。
  2) 3 个畸形 Clover（stmt count=-1；line type=unknown；file metrics
     coveredconditionals>conditionals）→ isError=true、Invalid Clover XML
     report、对应受控错误。旧 Cobertura/JaCoCo/路由回归随套件通过。
- 仅 fixture 级 Clover 验证，未运行真实 PHPUnit/Xdebug；格式依据上游源码
  Clover.php；新 parser/路由/输出均为真实 Dart 工具路径测试。

## 3. 成本、限制、回滚

- 成本：仅在显式 XML coverage 报告上扫描≤8MiB 文本；Clover 仅可能作为
  Cobertura 失败后的 fallback（合法 Cobertura 不会进入）；无新依赖/网络/
  后台/文件写入/工具。
- 限制：只把 type=stmt 算语句行，method/cond 不参与行计数；分支只用文件级
  metrics，不声称逐分支行映射；无 file metrics 时 branch 0/0；只支持成功
  Clover 的 fallback 路由/`project`错误归类；不打开源文件；仅 Windows 实测。
- 回滚：移除 Clover parser/fallback/schema 描述/测试/文档即回 LH-221；无依赖/
  存储/schema 迁移。

## 4. 验证与提交

- 定向：修改文件 `dart format`/`dart analyze` 无问题；Clover 合法/3畸形
  反例测试各1/1通过；既有 Cobertura/JaCoCo/根路由用例随套件通过。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture94
  文件0违规、`flutter analyze` 无问题、format182 文件0改；domain87、contracts2、
  adapters297、UI38、app59，总计 **483** 测试；Windows Release 成功（31.7s）。
- 本地提交（未 push/tag）：`e73261c` —
  `feat: summarize Clover XML coverage reports read-only`；随后 docs 收尾提交。
