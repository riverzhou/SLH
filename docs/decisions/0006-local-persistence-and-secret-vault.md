# ADR 0006: 本地设置持久化与用户级密钥保险箱

状态：已实施（2026-12-20），仅 Windows 主路径经过真实自动测试。

## 背景

此前主题、模型策略、profile 和密钥都依赖进程环境变量/内存状态，重启即丢，无法在
界面中快速切换。目标要求全部配置本地持久保存，并能通过界面配置、快速选择；密钥
不得明文进入设置文件、日志、质量报告或 Git。

## 决策

- 非敏感配置用 `LocalSettingsStore` 保存为应用数据目录下的 JSON（Windows：
  `%LOCALAPPDATA%/slh_app/settings.json`；macOS/Linux 使用各自约定目录），采用临时
  文件 + 重命名，损坏 JSON 不阻止启动。保存字段：主题、选中 profile、每个 profile
  的非敏感 endpoint、策略配置（摘要/截断/阈值/保留条数）。
- 密钥单独进入 `SecretVault`，UI 只知道“是否已配置 + 来源标签”，从不回显。
  Windows 用 `win32` 的 `CryptProtectData`/`CryptUnprotectData`（当前用户 DPAPI）
  将各自 profile 的密钥加密后存入 `secrets.vault`；加密文件不含明文。其他平台
  目前返回 `UnavailableSecretVault`（不落盘、不假装保存成功），后续可换成对应
  Keychain/Libsecret/KeyStore 适配器，不影响接口。
- **不引入 Flutter 插件**：本机 Windows 未启用 Developer Mode，`shared_preferences`
  与 `flutter_secure_storage` 需要插件 symlink；用纯 Dart 文件 + FFI 实现可避免要求
  用户更改系统设置。新增直接依赖仅 `ffi`/`win32`，只允许 `slh_app` 导入并已写入
  架构检查 allowlist。
- `AppSettingsBackend` 是 UI 与组合根之间的边界；`AppSettingsController` 只在内存
  持有当前状态，实际读写和连接重建由 app composition root 完成。UI 提供设置对话框：
  profile 快速选择、endpoint/key 编辑（key 只写）、主题切换、策略提示，并在顶栏
  常驻设置按钮。切换 profile 仅在未流式生成时允许；缺 endpoint/key 时诚实显示未配置。
- 选择过 profile 后，持久化 profile/endpoint/策略覆盖冲突的 legacy `SLH_*` 值；
  未选择过 profile 时保持原环境变量 legacy 启动。环境变量凭据仍可作为回退，且
  不是密钥时无需写入设置文件。
- 目前不持久化会话消息/历史；这部分仍只在内存，后续如做恢复需单独确认并加密/脱敏。

## 测试与回滚

`apps/slh_app/test/local_persistence_test.dart` 验证文件原子往返/损坏容忍、DPAPI
密文不含明文、重启后恢复主题/profile/endpoint/策略、设置文件无 key；
`packages/slh_ui/test/settings_ui_test.dart` 验证界面选择/保存/密钥不回显/主题
切换；`chat_ui_test.dart` 验证消息本地时间戳。回滚只需移除 app 的
`app_settings_backend.dart` 注入并改用 legacy `chatConnectionFromEnvironment`，
不会影响 adapter/domain 接口或已保存的密文文件。
