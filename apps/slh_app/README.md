# slh_app

Super Light Harness 的可执行 Flutter 壳。

## 这里放什么

- `lib/main.dart`：只挂载 `ProviderScope` 和 `SlhApp` 的进程入口。
- `test/app_smoke_test.dart`：真实入口能挂载工作区壳的冒烟测试。
- `android/`、`ios/`、`linux/`、`macos/`、`windows/`：Flutter 生成的五个平台壳；
  其中 `linux/` 只面向 Ubuntu 26.04+。除平台适配必需外不改生成结构。仓库不支持
  Web，不保留 `web/`；HarmonyOS 后续支持，届时单独加入平台壳与工具链。

当前步骤还没有需要组装的真实 adapter。后续这里负责选择并注入 contracts 的实现；
页面、组件和业务规则不放这里，更不能 import `agentic_harness` 或厂商 SDK。

## 运行

从仓库根先 `flutter pub get`，然后：

```bash
cd apps/slh_app
flutter run -d windows    # macOS 27+ M 系列用 macos；Ubuntu 26.04+ 用 linux；或已连接设备
```

测试：

```bash
cd apps/slh_app
flutter test
```

平台验证记录与未验证项见 [docs/quality.md](../../docs/quality.md)；完整规则见
[AGENTS.md](../../AGENTS.md) 与 [docs/architecture.md](../../docs/architecture.md)。
