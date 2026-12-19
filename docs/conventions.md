# 编码与命名规范

本文件解释 [docs/design-principles.md](design-principles.md) 第 5 节的操作细节。原则
冲突时以原则为准；本文与当前代码不一致时，先修正不一致，不要默默绕过。

## 1. 语言与格式

- 代码标识符、代码注释、测试名用英文；用户界面文案和面向人的文档用中文。不要在
  同一句测试名或注释里混用两种语言。
- 格式以 `dart format` 为唯一标准，缩进两个空格，行宽按 formatter 默认值。不要
  手工对齐参数或用注释关闭格式。
- 共享分析设置是仓库根 `analysis_options.yaml`，开启 `strict-casts`、
  `strict-inference`、`strict-raw-types` 和 `flutter_lints`。各包 `include` 根配置；
  Flutter 工具可能给 app 配置追加平台排除项，保持它们即可。
- 新代码不触发 analyzer 诊断。不要靠 `// ignore:` 逃避问题；确需忽略时写明具体 lint
  与不可避免的原因。
- 文件按“一个主要变化原因”拆分。没有行数硬指标；不要复制 2600 行的大类，也不要
  为了短而制造只有一句转发的层。

## 2. 目录归属

| 内容 | 放置位置 |
| --- | --- |
| 领域值对象、实体、纯规则 | `packages/slh_domain/lib/src/<领域概念>/` |
| 三个防火墙接口及其请求/结果类型 | 接口在 `packages/slh_contracts/lib/src/`；领域模型在 `slh_domain` |
| `agentic_harness` 适配 | `packages/slh_adapters/lib/src/harness/` |
| OpenAI Responses / Anthropic provider gateway | `packages/slh_adapters/lib/src/harness/providers/`（只碰上游客户端，不手写 SSE） |
| 主题、视觉 token | `packages/slh_ui/lib/src/theme/` |
| 按业务概念划分的页面、组件与界面状态 | `packages/slh_ui/lib/src/<概念>/` |
| 只被一个功能使用的小组件 | 该功能目录内；不要新建全局 `widgets/` |
| 两个以上功能真实复用的组件 | 先有复用事实，再放到明确的共享目录 |
| 组装根、Provider 覆写、平台生命周期 | `apps/slh_app/lib/`，不放 widget 细节或业务规则 |
| 仓库级检查、生成/评估脚本 | `tool/` |
| 核心规则/需求/架构/质量/路线图 | `docs/*.md`（如 `design-principles.md`、`requirements-baseline.md`、`target-architecture.md`） |
| 模型配置、A/B 协议、分析任务 | `docs/config/`、`docs/tasks/` |
| 外部参考地基与阅读笔记 | `docs/reference-foundations.md`、`docs/references/` |
| 许可/第三方声明、ADR | `docs/third-party-notices.md`、`docs/decisions/` |
| 截图/图像资产 | `docs/assets/` |
| 真实模型质量报告与原语料 | `tool/quality_reports/`、`tool/quality_corpus*.json`（报告端点等须脱敏后才能提交） |
| ADR | `docs/decisions/NNNN-kebab-title.md` |

不建名为 `utils/`、`helpers/`、`common/`、`misc/` 或 `core/` 的垃圾桶目录。需要共享的
函数应回到它所属的领域概念下，并有一个能说明职责的名字。领域目录用概念名（如
`session/`、`context/`、`tokens/`），不用 `models/`、`services/` 这种按代码形状划分
的目录。

### 2.1 根目录极简规则

- 根目录只允许 `README.md`、`AGENTS.md`、`LICENSE`、构建/工具必需的隐藏或配置文件
  （`.gitignore`、`.editorconfig`、`analysis_options.yaml`、`pubspec.yaml`、
  `pubspec.lock`）、以及工作区目录 `apps/`、`packages/`、`docs/`、`tool/`
  （未来新增目录须有获批任务并更新架构/检查器）。
- 其他 Markdown 文档、任务/分析/设计/参考/许可/ADR 全部放到 `docs/` 对应子目录；
  不在根目录新增笔记、临时说明、草稿、报告、截图或导出文件。
- `.dart_tool/`、`build/` 等生成物必须被 `.gitignore` 忽略，不入库；本地私有 endpoint
  配置/密钥/日志不得放仓库或写入文档/报告。公开文档使用
  `$SLH_CLOUD_BASE_URL` / `$SLH_STRATA_BASE_URL` 本地变量名或 `<redacted-*>` 占位。
- 新增根文件必须有不可替代的工具/构建需要，并在变更说明里说明；不能为了方便把文档
  堆在根目录。

当前已经存在的目录是参考实现：

```text
packages/slh_ui/lib/src/
├── slh_app.dart
├── theme/
│   ├── slh_theme.dart            # SlhColors ThemeExtension + light/dark ThemeData
│   ├── theme_mode_controller.dart # Riverpod 浅/深主题状态
│   └── theme_toggle_button.dart   # 真实可用的主题切换按钮
└── workspace/
    ├── workspace_pane.dart       # 枚举 + Riverpod 状态
    ├── workspace_primitives.dart # 品牌标记、overline、徽标、径向光
    ├── workspace_shell.dart      # 桌面宽三栏 / 手机与窄窗口底部导航外壳
    ├── session_pane.dart         # 新会话、当前会话、真实连接卡
    ├── conversation_pane.dart    # 紧凑线程、真实输入/发送/取消、欢迎区
    ├── conversation_message.dart # Markdown、思考/工具单行折叠、真实 usage/错误排版
    ├── code_highlighter.dart     # highlight_fork 194 grammar → 19 类语法 token
    ├── metrics_format.dart       # 精确数字/来源标签
    └── context_pane.dart         # 真实预算/usage、子代理、后台空态、策略真实状态
chat/
├── chat_connection.dart          # composition root 注入的 ModelGateway/PromptAssembler/Budget
└── chat_controller.dart          # ChatState/Notifier、真实流生命周期、子代理
```

只有在内容真实出现时才创建目录；不要在空目录里放 `.gitkeep` 预演未来。

## 3. 命名

| 对象 | 规则 | 例 |
| --- | --- | --- |
| 工作区包 | `slh_` + `snake_case` 领域/层名 | `slh_domain`、`slh_contracts`、`slh_ui` |
| Dart 文件 | `snake_case.dart`，表达主要概念或主要公开类型 | `workspace_shell.dart`、`prompt_assembler.dart` |
| 类型/枚举/扩展 | `UpperCamelCase`；缩写当普通单词 | `SlhTheme`、`OpenAiResponsesGateway` |
| 接口 | 直接用角色名，无 `I`/`Abstract` 前缀 | `PromptAssembler`、`ContextManager`、`ModelGateway` |
| 适配实现 | 来源/技术 + 角色名；仅纯类型翻译类加 `Adapter` | `HarnessContextManager`、`AnthropicGateway` |
| 领域模型 | 名词或名词短语；事件用过去分词或明确事件名 | `SessionState`、`AssembledPrompt`、`ModelEvent` |
| provider | `<概念>Provider` | `workspacePaneProvider` |
| Notifier / 控制器 | `<概念>Controller` | `WorkspacePaneController` |
| 方法 | 动词短语；异步方法仍用动词，不靠 `Async` 后缀 | `assemble`、`maybeCompress`、`stream` |
| 布尔值 | `is` / `has` / `can` / `should` + 事实 | `isWide`、`hasBudget` |
| 常量 | `lowerCamelCase`；私有常量不加 `k` 前缀 | `slhWideWorkspaceBreakpoint` |
| 枚举值 | `lowerCamelCase` | `WorkspacePane.conversation` |
| widget key | 稳定语义 + kebab-case 字符串，只在测试/集成需要时添加 | `Key('sessions-pane')` |
| 测试文件 | `<被测单元>_test.dart`；镜像 `lib/src/` 相对路径 | `test/workspace_shell_test.dart` |
| 测试替身 | 放在 `test/support/`，用 Fake/Stub/Recording 说明角色 | `RecordingModelGateway` |
| 文档文件 | 根目录仅 `README.md`、`AGENTS.md`；其他 `docs/` 下用 kebab-case（按主题放子目录） | `docs/design-principles.md`、`docs/config/models/cloud-deepseek-v4.1-flash.md` |
| ADR | 四位序号 + kebab-case 标题 | `0001-agentic-harness-distribution.md` |

不要用 `Manager`、`Helper`、`Util` 给新类型命名；`ContextManager` 是指令指定的防火墙
角色，是唯一明确的例外。不要用 `Impl` 后缀。技术来源本身就是实现名的一部分
（`OpenAi...`、`Anthropic...`、`Harness...`），这比 `Default...` 更有信息量。

厂商包和我们的接口可能重名。`src/harness/` 内 import `agentic_harness` 时使用固定前缀
`as harness`，或 `show`/`hide` 到所需符号，避免无前缀导入后把 `ContextManager` 等
同名类型带进 SLH 的公开签名。

## 4. 导入与公开 API

- 每个包只有一个公共入口 `lib/<package>.dart`。其他包导入它，不导入其
  `lib/src/**`。公共入口只导出有意的 API；不要 `export 'src/...'` 整目录转发。
- 同一包内用相对导入；跨包用 `package:`。绝不用 `../../packages/...` 之类的相对路径
  穿过包边界。
- 导入分组顺序为 Dart SDK、第三方/其他工作区包、本包的相对导入，组间空一行。
- `slh_contracts`、`slh_domain`、`slh_ui` 和 app 都不能 import
  `package:agentic_harness/...`；只有 `slh_adapters/lib/src/harness/` 下的文件可以。
- adapter 的公开函数/类的返回值和参数只用 SLH 的 contracts/domain 类型。vendor
  对象若需暂存，只放在 `src/harness/` 的私有实现细节里。
- 新公共类型先在所属包公共入口明确导出，再加跨包使用；不要提前为“可能复用”导出
  内部 widget。

## 5. Dart 与 Riverpod

- 用 `abstract interface class` 声明三个防火墙接口，不用抽象基类、mixin 或函数
  typedef 替代。domain/contracts 的类型默认不可变：字段 `final`，集合不被暴露为可
  直接修改的引用。确实需要状态变化时由明确的 controller 或状态对象负责。
- 优先用 `final`、模式匹配、`switch` 表达式和 sealed 类型处理封闭事件集合，减少
  “未知事件静默忽略”的分支。不要为了炫技使用难懂的元编程。
- 共享的业务/界面状态放 Riverpod，不把规则塞进 `build()`。只有影响单个 widget 的
  悬停、展开、动画、滚动等短暂状态可以在 `State` 内。
- provider 定义在它服务的功能附近；只有真正跨功能或被 app 覆写时才上移。当前
  `workspacePaneProvider` 用 `NotifierProvider` + `Notifier`，不引入代码生成。
- `slh_ui` 只接收接口/领域对象和回调，不创建 HTTP 客户端、数据库或密钥存储。选择
  实现及 Provider 覆写在 `slh_app`。
- 不吞异常，不返回假的成功值；错误、取消、重试和流结束语义在第 2 步接口契约中定义
  后，按同一份契约在所有实现和测试里遵守。不要用 `catch (_) {}` 或把错误转成空流。
- 用户可见状态必须诚实：未知显示“尚未估算”，没有能力就不渲染可操作控件。不要用
  装饰性数字或假开关占位，除非明确标注为不可交互的设计占位且不会诱导误认。
- 资源和订阅要有明确归属：流订阅、控制器、取消令牌不得泄漏。`dispose` 和取消路径
  跟功能一起测试。

## 6. 依赖与版本

- 新运行时依赖必须由当前步骤的需求驱动，说明用途；不因为“生态常用”而添加。
  UI 只从获准的 Flutter/Riverpod/`material_ui` 及下列经批准依赖中取包，后端库只进
  adapters。`highlight_fork 1.1.0`（精确版本，纯 Dart）提供代码语法高亮；
  `flutter_markdown_plus 1.1.0`（官方 flutter_markdown 的维护续作）+ `markdown 7.4.0`
  提供 GFM 正文解析/渲染，仅在 `workspace/markdown_content.dart` 使用；代码围栏保留
  我们的 `pre` builder 与 `SlhColors.syntax*`，不联网、不用 HTML 渲染。
- 多语言/代码字体采用**随包 OFL 资产**：`NotoSans-VF.ttf`（拉丁/希腊/西里尔）+
  `NotoSansSC-VF.ttf` / `NotoSansTC-VF.ttf` / `NotoSansJP-VF.ttf` /
  `NotoSansKR-VF.ttf`（简中/台繁/日/韩回退）与 `JetBrainsMono-VF.ttf`（代码），在
  `packages/slh_ui/pubspec.yaml` `flutter.fonts` 声明并
  由 ThemeData/代码样式指定 `package: 'slh_ui'`；不得在 lib/test 中硬编码系统字体
  路径或依赖操作系统是否安装中文字体。许可证全文 `OFL-*.txt` 随包保留并同步
  `docs/third-party-notices.md`。
- `agentic_harness` 在第 3 步已按真实 API 核对并锁定为 `agentic_harness: 2.2.0`。
  保持精确 hosted 版本，不得写 `^`、`any`、git submodule 或浮动分支；升级前重新
  核对实际 API。lockfile 提交在仓库根。
- 不使用 `flutter pub add` 的默认 caret 结果替代手工检查。改完版本声明后从仓库根运行
  `flutter pub get`，确认 `pubspec.lock` 解析到的版本等于声明。
- 不使用 `dependency_overrides` 绕开上游问题。若要 fork 或改来源，先停下记录原因，
  更新 ADR，再把依赖切到明确的 fork 版本/固定引用；见 ADR 0001。
- 所有工作区成员使用 `resolution: workspace`；新成员还要登记到根 `pubspec.yaml`、
  `tool/check_architecture.dart` 和架构文档，否则检查不算生效。
- 每季度复核 `agentic_harness` 的 changelog 和实际适配代码；没有升级需求就不追新。

## 7. 文档与决策

- 根文档各司其职：`README.md` 面向第一次来的人；`AGENTS.md` 面向编码代理；
  `docs/design-principles.md` 是稳定的工程规则；`docs/decisions/` 记录为什么这样定。
- 同一事实只保留一个权威来源，其余地方用链接。不要复制大段规则造成两处漂移。
- `docs/roadmap.md` 是当前进度与确认门的唯一来源。完成一步后更新它，但在用户确认前
  不要自行把后续步骤标为进行中。
- 改了命令、依赖、公共接口、边界、策略默认值或当前状态，就在同一变更中更新对应
  文档与 `AGENTS.md`（若工作方式变了）。
- 影响边界、依赖来源、公共契约、存储方式或难回滚的决定用 ADR。ADR 包含：状态、
  日期、背景、决定、后果、何时重审。已接受的决定不重写历史；被推翻时标为
  `Superseded by NNNN` 并新建一条。
- 文档链接用相对路径，文件名和标题一致；命令块必须是可以直接复制执行的。验证
  结果写明日期、环境和实际跑过的命令，未跑的不要写成已验证。

## 8. 测试布局

- 单测放包自己的 `test/`，镜像 `lib/src/`；widget 测试放 `slh_ui/test/`；应用入口
  冒烟测试放 `apps/slh_app/test/`；跨包真集成测试在 `apps/slh_app/integration_test/`。
- 测试名用英文行为句，写清“在什么条件下发生什么”，不用 `test 1`。`group` 按行为
  或公开 API 分组，不按私有方法分组。
- 标准测试不访问网络或依赖本机 Strata；用脚本化的假 transport / MockClient / Fake
  `ModelGateway`。真实模型或本地 Strata 只放在显式的手动集成/质量任务里。
- 不受控的时间、随机数和 ID 通过注入或固定值固定，不出现在缓存稳定前缀里。
- 测试替身放 `test/support/`，不能为了测试方便把 fake 塞进 `lib/src/`。
- 测试数量不是目标。每一条防火墙、预算、前缀稳定、压缩和流式语义都要有最小的能
  抓住回归的断言；详细门槛见 [quality.md](quality.md)。

## 9. 配置、本地数据与秘密

- 策略阈值、开关和模型参数属于配置，不属于 widget 常量。配置模型和默认值的归属
  在第 2 步领域模型确定后落地，不能散落成多个 `const`。
- 表结构、迁移和 row ↔ domain 映射留在 `slh_storage`；不在 UI 查询表，不把 drift
  的 `DataClass` 传给 `ContextManager`。
- API Key 只通过 `flutter_secure_storage` 存系统 keychain；明文不进入 drift、日志、
  crash 信息、prompt 或提交物。日志只能记录经过脱敏的端点、状态和耗时。
- 测试夹具使用假 key 和假响应；真实用户会话样本进入质量语料前要脱敏并取得许可。

## 10. 变更检查表

1. 新文件放在正确的领域目录，名字和主要类型一致。
2. 新 import 是否在 [架构表](architecture.md#31-导入规则) 内？
3. 新公开 API 是否通过包公共入口导出，是否泄漏了 `src/` 或 vendor 类型？
4. 新配置是否可开关，默认值是否有依据？
5. 测试是否覆盖成功、失败/取消和边界，而不只是 happy path？
6. 是否真的运行了格式、检查、分析和相关测试？
7. 文档、路线图和验证结论是否同步？
