# LH-261 编程助手长程任务卡：声明安装 store 的受控 CLI 入口

> 状态：**已完成（2026-12-22）**。为 ADR0014 的 `CapabilityManifestInstallStore`
> 提供显式本地 CLI `slh_capabilities`（bin/slh_capabilities.dart →
> app `capability_manifest_cli.dart`）：list/install/upgrade/uninstall 仅管理
> 禁用声明副本，不加载/执行/注入插件，也不读取密钥或联网。

## 1. 实现

- 新 bin `apps/slh_app/bin/slh_capabilities.dart` 调 `runCapabilityManifestCli`；
  usage 明确所有命令需要 `--store <directory>` 显式目录（不默认扫描/不隐式写
  LOCALAPPDATA）、workspace+relative路径；
  `--store` 可位于命令前后（要求唯一且非空，否则64）。
- 命令：
  - `list` → `installed capability declarations: N` + 每项 id/version/kind/
    sha256/stored/enabled=false executed=false；
  - `install <workspace> <relative>` → 调用 store.installFromWorkspace，打印
    `Installed disabled capability declaration copy: ...`；
  - `upgrade <workspace> <relative>` → store.upgradeFromWorkspace，打印 Upgraded；
  - `uninstall <manifest-id>` → store.uninstall；缺失返回66，成功打印源 workspace
    untouched；参数/usage错误64，FormatException拒绝65，FileSystemException66；
  - `--help`/`--version` 单参数短路（version 用共享 `slhCliVersion`，打印
    `slh_capabilities <version>`）；未知命令64。
- 输出仅声明元数据摘要，不回显 raw prompt/evidence/limitation、不打印源内容；
  无新依赖/权限/secret读取/网络/模型/工具执行；全部仍默认禁用声明副本。

## 2. 测试与限制

- 新 `apps/slh_app/test/capability_manifest_cli_test.dart` +2 tests（app70→**72**、
  总512→**514**）：直接 runCapabilityManifestCli 走 install/list/upgrade/
  uninstall成功、源bytes不变、重复uninstall66、裸list无store64、bad manifest65
  无raw、--version；以及真实 bundled Dart 子进程调用 bin/slh_capabilities
  install/list 成功且无raw/源bytes不变。
- 定向该 test文件2/2通过；format/analyze无问题；限制：仅声明管理 CLI，未接
  app UI/模型工具/真实启用/权限审批/隔离执行；未做交互式确认（操作者直接运行
  受信 CLI）；无默认store路径；仅Windows；未做真实桌面/控制台TTY走查。

## 3. 验证与提交

- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture101
  文件0违规、`flutter analyze` 无问题、format196 文件0改；domain89、contracts2、
  adapters307、UI44、app72，总计 **514** 测试；Windows Release 成功（5.7s）。
- 本地提交（未 push/tag）：`a0133f0` —
  `feat: add local capability declaration management CLI`；随后 docs 收尾提交。

## 4. 提交

（待 docs commit 后填入 hash。）
