# slh_ui

Super Light Harness 的 Flutter 展示层，只负责主题、布局、组件和界面状态。

## 边界

- 可以依赖：`slh_contracts`、`slh_domain`、`flutter`、`material_ui`、
  `flutter_riverpod`。
- 不得依赖：`slh_adapters`、`agentic_harness`、drift、模型 SDK；不得在 widget
  中发请求、开数据库或读取密钥。
- 公共入口只有 `lib/slh_ui.dart`；具体实现都在 `lib/src/`。

## 当前内容

- `lib/src/slh_app.dart`：`MaterialApp` 根。
- `lib/src/theme/`：SLH 的双主题色板（浅色 Iris / 深色 Midnight Iris）、`SlhColors`
  `ThemeExtension`、`themeModeProvider` 与主题切换按钮。
- `lib/src/workspace/`：两档响应式壳与独立面板文件；桌面（≥ 1200）同时显示
  会话/对话/上下文，手机与更窄窗口（< 1200）用底部 `NavigationBar` 单面板切换。
  参考比例是 PC 16:9 / 16:10 与手机 1:2，不提供独立中屏/平板布局；三个面板始终
  可到达，`workspacePaneProvider` 保存选择。
- `workspace_primitives.dart`：`SlhOverline`、`SlhBadge`、`SlhBrandMark`、
  `SlhRadialGlow` 四个真实复用的视觉原子。
- 界面目前是第 1 步的可运行骨架，不连接任何模型或数据，不产生 token 数字。
- 主题切换真实可用：对话页头部或手机各面板顶部有月亮/太阳按钮，使用 Riverpod 状态
  即时切换浅色/深色；当前会话内有效，尚未持久化到重启。
- 上下文检查器含「后台任务」列表卡：第 1 步仅显示“尚无任务 / 待接入”空态，不执行
  真实任务，也不展示演示任务；真实任务语义见 [UI 设计规范](../../docs/ui-design.md) §9.1。

## 验证

从本目录运行（不要在仓库根直接跑该包的测试，否则 `material_ui` 着色器资产可能不入
测试包）：

```bash
flutter test
```

完整规则见 [UI 设计规范](../../docs/ui-design.md)、
[架构说明](../../docs/architecture.md)、[命名规范](../../docs/conventions.md) 和
[AGENTS.md](../../AGENTS.md)。
