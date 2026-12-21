# LH-200 编程助手长程任务卡：trace 捕获创建前预检导出目标

> 状态：**已完成（2026-12-21）**。修复 LH-199 暴露的浪费路径：目标已存在或
> 父目录缺失时，之前要跑完整个模型会话才在 close 导出阶段失败。现在共享创建入口
> `OptInTraceCapture.maybeCreate` 会在 gateway 创建/模型调用前拒绝，UI bootstrap
> 返回 null 且不包装，CLI 退出 64；close 时 writer 仍二次防竞态。

## 1. 目标与范围

- `apps/slh_app/lib/src/trace_capture.dart` 的 `OptInTraceCapture.maybeCreate`：
  - 保留既有顺序：disabled 返回 null；enabled 空 path 抛 ArgumentError；非 Windows
    抛 UnsupportedError；
  - 在 Windows 检查后，以 `FileSystemEntity.typeSync(path, followLinks:false)` 要求
    目标为 notFound（已存在文件/目录/symlink 等一律拒绝，不删除不覆盖）；
  - 父目录用 followLinks:true 要求已是 directory（不自动创建）；
  - 预检失败使用有界 ArgumentError（`Export destination must not already exist.`
    或 `Export parent directory must already exist.`），路径探测本身的
    FileSystemException 转为受控 ArgumentError；不回显文件内容、不写盘。
- 现有调用方自动受益：`chatConnectionFromEnvironment` 的既有关闭逻辑在预检失败时
  返回 null，不创建允许包装的连接；`CliTraceCapture.fromEnvironment` 在 `slh_chat`
  创建 gateway 前抛出，CLI 输出 `trace 配置错误` 并退出 64，不会耗掉模型调用。
- 非目标：不创建空文件/不创建父目录、不做自动轮转、不验证 ACL/实际写入权限、
  不改变 writer 的最终二次检查/原子新建/不覆盖语义、不增加依赖/prompt/tool/flag。

## 2. 测试

- `trace_capture_test.dart` 改/增 3 处：
  - 新 preflight test 覆盖已存在普通文件（数据不变）、缺失父目录（目录仍不存在）、
    同路径目录目标；
  - 原 existing destination test 改为先创建 capture，再让目标在 close 前出现，
    证明 writer 二次检查仍抛 FormatException、不覆盖用户数据/无 temp 残留；
  - 新 chat bootstrap 回归：已有目标时返回 null、原文件与目录条目不变。
- `cli_trace_capture_test.dart` 改/增 2 处：已有目标在
  `CliTraceCapture.fromEnvironment` 创建期即抛 ArgumentError 且原内容/目录不变；
  目标在 preflight 后出现时 `closeAndExport` 仍抛错不吞。
- 手动真实 CLI：已有目标 + 不可达 loopback 端口运行
  `SLH_TRACE_CAPTURE=1 SLH_TRACE_EXPORT_PATH=<existing> dart run .../slh_chat.dart`，
  退出 64、stdout 空、stderr 固定 `trace 配置错误`，原文件 sha256 未变，未进入网络。

## 3. 成本、限制、回滚

- 仅显式开启 trace 时在创建期做两次同步 typeSync（微小局部 I/O），默认关闭零变化；
  不新增依赖/提示/工具 schema/后台；不写文件、不改变权限或隐私边界。
- 仍有 TOCTOU：预检后目标可能被外部创建；close writer 的 notFound+exclusive temp+
  rename 二次防线保持不变（测试覆盖）。preflight 只验证父目录存在与目标不存在，
  不保证 ACL/磁盘空间/实际可写；这种失败仍在 close 时明确报告且不覆盖。
- 回滚：移除 maybeCreate 的预检 block 并恢复/删除对应测试/文档即回 LH-199；
  无存储/schema 迁移。

## 4. 验证与提交

- 定向：新增/修改 3 个测试文件定向运行共 13 个 trace tests 通过；修改文件
  `dart analyze` 无问题。真实 CLI 已有目标探针退出64，stdout空，原文件 sha256 不变。
- 全量（默认 env）：architecture 90 文件0违规；`flutter analyze` 无问题；格式176
  文件0改；domain87、contracts2、adapters280、UI38、app43，总计 **450** 测试通过；
  Windows Release 构建成功。本轮单次完整通过，无新增时序失败。
- 本地提交（未 push/tag）：`0fb29db` —
  `fix: preflight trace export targets before gateway work`；随后 docs 收尾提交。
