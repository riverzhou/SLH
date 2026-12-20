# LH-42 编程助手长程任务卡：CMake / CTest 构建树发现与 test_filter

> 状态：**已完成（2026-12-20）**。承接 LH-35 生态发现、LH-37/38 test_filter；
> 用户授权长程目标自动排期。本卡把 C/C++ 常用 CTest 构建树纳入 project_checks，
> 并支持安全地重跑匹配 CTest 正则的测试，不自动安装/配置工具。

## 1. 目标

1. **发现**：仅在真实 `CTestTestfile.cmake` 存在时发现 `ctest-test [test]`：
   - 根存在 → `ctest --output-on-failure`，source `CTestTestfile.cmake`；
   - 否则根 `build/CTestTestfile.cmake` → `ctest --test-dir build ... --output-on-failure`；
   - 若对应 `CMakeCache.txt` 含 `CMAKE_CONFIGURATION_TYPES`（multi-config），
     命令加 `-C Debug`（不猜测其它配置）；不支持无 CTest 文件的裸 CMakeLists。
2. **filter**：`_commandWithTestFilter` 增 `ctest-test` → `${command} -R <quoted>`；
   仍只 kind=test、单引号 argv、既有校验/evidence 字段；更新受支持列表/错误文案
   （8 个内置 test id + Node 脚本）与 tool description。
3. **证据**：自动测试（需 bash+cmake+ctest，否则跳过）用真实 CMake
   `LANGUAGES NONE` fixture（adds_ok=`cmake -E true`、adds_wrong=`cmake -E false`）
   配置 build/CTestTestfile.cmake，断言 discovery、pass/fail filter、executed_command/
   test_filter/evidence 与 root CTestTestfile fallback；ignored `.local/lh42_probe/cpp`
   手探针再验证真实 run_check。CTest test_summary parser 留后续，不在本卡伪称完成。
4. 全量门禁、文档、本地 commit、干净树。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-42.1 | CTest discovery | root/build CTestTestfile；multi-config 加 -C Debug；source 正确；无文件不发现 | **已完成** |
| LH-42.2 | ctest test_filter + 描述/错误 | -R 单引号 argv；描述/错误列 ctest-test；旧 checks 不变 | **已完成** |
| LH-42.3 | 真实证据 | CMake fixture build + project_checks；filter pass/fail；root fallback；ignored probe | **已完成** |
| LH-42.4 | 收尾 | 任务卡/quality/README/AGENTS/roadmap/architecture、全量门禁、本地 commit、干净树 | **已完成** |

## 3. 明确不做

- 不自动运行 `cmake -S/-B`、不安装 CMake/g++/Ninja、不修改 CMakeLists/CTestTestfile；
  不发现未配置的 raw `CMakeLists.txt`；不递归扫描任意 build 目录。
- 不实现 CTest 输出 test_summary parser（另立下一卡）；不改默认 run_check/
  attempts/background/exit/hints；不新增仓库依赖/ADR。

## 4. 成本/风险/回滚

- R1：project_checks description 351→358（+7），run_check description 824→845
  （+21）；无新 schema 字段。改动仅 discovery、filter 分支、描述/错误与测试。
- 风险：multi-config 固定默认 `-C Debug`，只构建 Release 的树需用户自行选择；
  CTest `-R` 是原生 regexp，不控制匹配数；只认 root/build 两个位置；其它平台/
  generators 未验证。回滚 revert feature commit，旧生态行为不变。

## 5. 交付结果

- **已落地**：`_discoverProjectChecks` 在根 `CTestTestfile.cmake` →
  ctest-test `ctest --output-on-failure`（source CTestTestfile.cmake），否则根
  `build/CTestTestfile.cmake` → `ctest --test-dir build ... --output-on-failure`
  （source build/CTestTestfile.cmake）；对应 CMakeCache.txt 含
  `CMAKE_CONFIGURATION_TYPES` 时加 `-C Debug`。`_commandWithTestFilter` 增
  ctest-test `-R <quoted>`。R1 description project_checks 351→358（+7）、
  run_check 824→845（+21）；错误列表/受支持列表加 ctest-test；无新
  schema/工具/依赖/ADR；不自动 configure/不扫任意目录/不发现裸 CMakeLists。
- **证据**：`run_check_filter_test.dart` 新增1测试→**232 测试**
  （domain38/contracts2/adapters148/UI26/app18；格式120、架构62、analyze/Windows
  Release通过；0模型调用、无新pub依赖/许可）：真实 CMake 4.2.3 `LANGUAGES NONE`
  fixture（adds_ok=cmake -E true，adds_wrong=cmake -E false）经 `cmake -S . -B
  build`（本机默认 VS 18 2026 multi-config）生成 build/CTestTestfile.cmake；
  project_checks 命中 ctest-test/build 覆盖；run_check filter `^adds_ok$` PASS、
  `^adds_wrong$` FAIL，证据 test_filter/executed_command 与 `-R '...'` 正确；
  另 root CTestTestfile 临时树断言 `ctest --output-on-failure` 回退。缺 bash/
  cmake/ctest 时测试 return 不伪造。ignored `.local/lh42_probe/cpp` 手探针：
  discovery 命令含 `--test-dir build -C Debug --output-on-failure`；filter
  `adds_ok$` PASS/exit0/112ms，`adds_wrong$` FAIL/exit8/108ms；尚无 ctest-test
  test_summary（parser 留下一卡）。
- **限制/未验证**：只认 root/build 已配置 CTest 树；multi-config 默认 `-C Debug`
  不猜测其它配置；`-R` 为 CTest 原生 regexp；未实现 CTest 摘要/其它目录/平台/
  generators；ignored fixture 未入库。
- **本地提交（未 push/tag）**：`a4aff7e` — `feat: discover configured CTest trees
  and filter tests`；本卡收尾文档另见随后 `docs: close LH-42 ...` 提交。
