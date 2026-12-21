# AGENTS.md — Super Light Harness 编码代理手册

本文件面向所有编码代理与贡献者。先读以下顺序，再动手：

1. [docs/design-principles.md](docs/design-principles.md) — 工程宪法（为什么、不可绕过约束）。
2. [docs/roadmap.md](docs/roadmap.md) — **唯一路线真源**：当前阶段、范围、验收门、非目标。
3. [docs/methodology.md](docs/methodology.md) — 如何调研/决策/实现/验证/记录与汇报。
4. [docs/architecture.md](docs/architecture.md) — 分层、导入防火墙、能力 seam、数据与状态。
5. [docs/ui-design.md](docs/ui-design.md) — Prism / Lightfield · Iris / Midnight Iris 视觉与交互。
6. [docs/conventions.md](docs/conventions.md) — 命名、目录、Dart/Riverpod、依赖、字体/许可、文档与测试。
7. [docs/quality.md](docs/quality.md) — 命令、质量门、真实证据与限制。

长期设计参考：[四家开源 Harness 提示词/代码系统调研](docs/references/open-source-harness-prompt-and-code-system-research.md)
（Qwen Code / DeepSeek Harness / OpenCode / Flutter Agent Harness，固定 commit/许可证）。
参考是证据与灵感，**不是实施授权，也不是可直接复制的代码/提示词**。

## 1. 当前阶段与工作纪律

- 五个原始步骤与 Stage B 已实现：分层/契约/gateway/流式 UI/上下文策略与质量门；
  model profile、版本化提示资产、capability manifest/switch/budget 纯 domain 骨架；
  本地设置 JSON、Windows DPAPI 密钥库、设置对话框/快速选 profile、消息时间戳。
- **当前：C1/C2/C3、C4 只读观察（含 Windows UIA AX 树、浏览器错误诊断、无障碍树、只读截图）、C5a 工作台最小切片、C5b 真实本地 Qwen 端到端编码验证、C5c 纯 Dart CLI code-mode 集成、C5d 持久化 checkpoint/restore、C5 LH-2.1 working_set 动态上下文（opt-in）、LH-2.2 checkpoint_delete、LH-3 bash 超时进程树收尾、LH-4 去 PowerShell（Dart FFI Job Object）、LH-5 清空剩余 PowerShell 调用（Dart FFI 窗口/UIA）、LH-6 超时转后台 handoff（bash_job）、LH-7 Dart 真实诊断与文件版本（code_diagnostics）、LH-8 Dart LSP 符号大纲（code_symbols）、LH-9 Dart LSP 定义/引用导航（code_definition / code_references）、LH-10 Dart LSP 补全与重命名预览（code_completion / code_rename_preview）、LH-11 受控应用 Dart LSP 重命名（code_rename_apply）、LH-12 Dart LSP 工作区符号搜索（code_workspace_symbols）、LH-13 Dart LSP 格式化（code_format）、LH-14 Dart LSP Code Actions 只读预览（code_actions）、LH-15 工作区隔离 Git Worktree（worktree_list/create/remove）、LH-16 worktree 内项目检查（project_checks/run_check workdir）、LH-17 worktree 内 Git 状态与差异（git_status/git_diff workdir）、LH-18 原子批量精确编辑（apply_edits）、LH-19 Unified Diff 补丁应用（apply_patch）、LH-20 apply_patch 兼容性增强（no-newline/CRLF/新建/删除）、LH-21 Dart LSP Hover 悬停信息（code_hover）、LH-22 多语言只读 LSP 导航（`code_symbols` / `code_definition` / `code_references` / `code_hover`）、LH-23 多语言补全与工作区符号（`code_completion` / `code_workspace_symbols`）、LH-24 多语言诊断与 Code Actions（`code_diagnostics` 非 Dart 显式文件 / `code_actions`）、LH-25 多语言格式化与受控重命名（`code_format` / `code_rename_preview` / `code_rename_apply`）、LH-26 真实多语言 server 验证与协议兼容加固（pyright/TS5/rust-analyzer；URI/capability/quiescence/进程树）、LH-27 任意语言 LSP 的 settings 与 readiness 配置（workspace/configuration、自定义 wait_for_server_status）、LH-28 工作区符号自动语言选择（manifest→server、自动 seed）、LH-29 非 Dart 诊断的目录/工作区扫描（单 server、≤20 文件）、LH-30 单 server 会话批量诊断（一次 initialize/逐文件 didOpen）、LH-31 单调用多 server 诊断分组（opt-in all_languages/共享预算）、LH-32 run_check 结构化测试失败摘要（Dart/pytest/Go/Cargo，test_summary/failed_tests）、LH-33 Node/JS 测试器结构化摘要（Node test/Jest/Vitest）、LH-34 run_check 目标测试筛选（可选 test_filter/单引号 argv）、LH-35 project_checks 更多生态（.NET/Maven/Gradle）、LH-36 dotnet test 结构化摘要（英文/中文 xUnit）、LH-37 .NET/Maven/Gradle test_filter、LH-38 Node/Jest/Vitest test_filter（脚本体识别，npm/pnpm 转发）、LH-39 run_check 每 attempt 日志/摘要证据、LH-40 Maven/Gradle 真实验证（ignored .local）、LH-41 Maven/Gradle 结构化测试摘要、LH-42 CMake/CTest 已配置构建树发现与 test_filter、LH-43 CTest 结构化测试摘要、LH-44 code_implementation 只读实现定位、LH-45 code_type_definition 类型定义导航、LH-46 code_signature_help 签名帮助、LH-47 只读 browser_screenshot、LH-48 code_call_hierarchy 调用层级导航、LH-49 code_document_highlights 局部符号高亮、LH-50 跨 server LSP 真实验证、LH-51 只读 git_log、LH-52 只读 git_show、LH-53 只读 git_blame、LH-54 browser_screenshot full_page、LH-55 code_call_hierarchy max_depth、LH-56 git_diff stat_only、LH-57 code_type_hierarchy 类型层级、LH-58 browser_screenshot selector、LH-59 只读 git_branch_list、LH-60 selector 非法 CSS 诊断、LH-61 code_selection_range 语法选择范围、LH-62 code_folding_range 代码折叠范围、LH-63 git_diff rev 比较、LH-64 git_branch_list remotes/detached HEAD、LH-65 只读 git_tag_list、LH-66 code_inlay_hints 内联提示、LH-67 git_diff name_only、LH-68 只读 git_merge_base、LH-69 git_log author/grep 过滤、LH-70 git_log since/until 日期过滤、LH-71 git_diff ignore_whitespace、LH-72 git_show name_only/ignore_whitespace、LH-73 多模态截图输入（本地 Qwen 视觉实测）、LH-74 多模态 UI/能力补齐、LH-75 任意语言可信项目检查注册表（`SLH_PROJECT_CHECKS`）、LH-76 只读 LSP 文档链接与代码透镜（`code_document_links` / `code_lenses`）、LH-77 LSP WorkspaceEdit resource operations 写前拒绝、LH-78 自定义检查安全测试筛选模板（`test_filter_template`）、LH-79 LSP server `manifest_files` 自动选择、LH-80 `code_actions` 只读 `codeAction/resolve`、LH-81 `code_document_links` 只读 `documentLink/resolve`、LH-83 `code_completion` 只读 `completionItem/resolve`、LH-84 只读 LCOV `coverage_summary`、LH-85 `coverage_summary` 支持 Go coverprofile、LH-86 `coverage_summary` 支持 Python coverage.py JSON、LH-87 `coverage_summary` 支持 Istanbul coverage-final.json、LH-88 coverage_summary UTF-8 BOM 修复、LH-89 code_workspace_symbols opt-in all_languages、LH-90 run_check flaky retry evidence、LH-91 all_languages 真实 Dart+Go 验证、LH-92 coverage_summary 报告上限 8 MiB、LH-93 coverage_summary 支持 Cobertura XML、LH-94 Cobertura XML 边界/BOM 回归测试、LH-95 逐调用审批 seam + browser_interact（切片 A）、LH-96 desktop_interact（Windows UIA 切片 B）、LH-97 browser_interact 验收边界/超时测试、LH-98 desktop_interact 敏感/只读/禁用控件真实测试、LH-99 UIA lookup 节点预算真实有界修复、LH-100 browser_interact 最终输出填值脱敏、LH-101 同源查询编码脱敏真实 E2E、LH-102 desktop_interact 最小化窗口显式拒绝、LH-103 bash 临时脚本并发碰撞修复、LH-104 desktop_interact 批准后最小化竞态真实测试、LH-105 bash 大输出 spill 文件并发碰撞修复、LH-106 run_check evidence 文件名并发防碰撞加固、LH-107 checkpoint id 并发碰撞加固、LH-108 performWin32UiaAction 平台边界最小化保护、LH-109 desktop_interact 批准后窗口标题变化真实测试、LH-110 审批等待中 dispose/cancel 后迟到批准拒绝、LH-111 UI 新会话清理 pending approval、LH-112 审批 handler 清除/替换后迟到批准拒绝、LH-113 新会话 pending approval 无 cancel-token 回归、LH-114 审批结算清理/旧 stream 所有权、LH-115 真实 offscreen UIA 目标审批前拒绝、LH-116 browser_interact URL 长度/控制字符审批边界、LH-117 只读浏览器观察工具 URL 边界一致化、LH-118 desktop_interact 审批显示字段有界化、LH-119 browser_interact 可选审批后截图、LH-120 浏览器观察截断 UTF-16 代理对安全、LH-121 工作区只读工具截断 UTF-16 代理对安全、LH-122 剩余截断路径 UTF-16 代理对安全、LH-123 截断审计收尾（Windows 标题/质量报告 answer）、LH-124 只读浏览器截图 artifact 文件名并发唯一化、LH-125 browser_interact 截图失败/超时临时 artifact 清理、LH-126 截图失败清理 tracker 可测化/确定性测试、LH-127 browser_interact 审批前浏览器可用性预检已完成。** C2 edit/write/bash
  有 read-before-edit/sha256/原子写；C3 `project_checks`/`run_check` 有 manifest 来源、
  exit/timeout/attempts≤2/failure hints/evidence；C4 只读 `browser_snapshot`（http(s)
  URL、headless DOM、无点击/输入）、Windows `desktop_list_windows`（窗口标题+hwnd）与
  `desktop_accessibility_tree`（UIA Control View，有界 depth/nodes/chars、20s 超时，
  无输入/激活/截图）、`browser_diagnostics`（CDP console/异常/失败网络摘要；无
  body/header/cookie）、`browser_accessibility_tree`（CDP role/name outline，有界
  depth/nodes/chars）与 `browser_screenshot`（headless Chrome/Edge 只读 PNG，
  路径/bytes/尺寸/sha256，系统临时目录；LH-54 起可选 full_page 经 CDP 捕获完整
  可滚动高度≤16384px；LH-58 起可选 selector 经 CDP 捕获元素 bounding box，
  不输入/不改 workspace）；仅 edit + observe
  启用（观察 `code_workspace.v10`；LH-95 受控输入 `v11`）；C5a 有 `working_set`、
  `restore_file`（当前连接会话内原始字节回滚/新建删除/外部改动拒绝）、设置对话框持久化
  codeEdit/codeObserve；LH-95 起有逐调用审批 broker/UI panel/CLI prompt 与
  `browser_interact`（A 切片）+ `desktop_interact`（B 切片）；coverage 生成/自动解析、LSP
  resource operations/全仓格式化、未授权子代理/插件仍无；worktree 与 Dart/多语言代码
  智能 LSP 已落地（见下文 LH-22–LH-127）。
- 阶段顺序（唯一真源 [roadmap.md](docs/roadmap.md)）：
  A 文本 Harness → B 运行时基础 → C0 规划 → C1 只读代码理解 → **C2 受控编辑 +
  统一 bash + 项目验证 → C3 自动化测试/证据 → C4 浏览器/PC 自动化 → C5 长任务/
  工程深化 → C6 可选插件** → D 跨平台发布/长期演进。
- 只做当前已确认阶段；写完代码、测试、文档、验证、审阅后汇报并停。不得“一边等确认
  一边开始下一步”。需求与原则冲突时先说明冲突/代价/备选，不自行换方案。
- **C4 受控输入（用户已确认 C：AB 都做、全部授权；LH-95/LH-96 均已交付）**：
  [ADR 0010](decisions/0010-c4-controlled-input-proposal.md) 已接受。LH-95 新增
  domain `SlhInputApprovalBroker`、UI 审批 panel、CLI 交互确认、`browser_interact`
  （gate `SLH_CODE_MODE=edit`+`SLH_OBSERVE=1`+`SLH_BROWSER_INTERACT=1`，v11 prompt）；
  每次调用必须用户逐次批准，无 surface/拒绝/取消零动作，隔离临时 headless，
  click/fill/press 有界，文本脱敏，跨域停/超时清理。LH-96 新增 Windows UIA
  `desktop_interact`（gate `SLH_DESKTOP_INTERACT=1`+有效 `SLH_DESKTOP_ALLOWLIST`：
  显式 hwnd+精确唯一 UIA 元素 Invoke/ValuePattern.SetValue，先审批、再重验窗口，
  value 脱敏，COM/20s isolate 清理，password/readOnly/disabled/offscreen/歧义拒绝）；
  不得绕过逐调用审批或把 session 开关当审批。

## 2. 北极星、优先级与当前模型范围

- 总宗旨见 design-principles §0：**效率、效能、快速、节省**；正确性/安全/诚实是
  硬底线，不能为了 token/速度牺牲；每个 add-on 回答 R1/R5 的成本收益，未证实默认关。
- 决策顺序：用户明确授权/风险边界 → 安全/隐私/权限/数据完整性 → 任务正确性与
  可验证性 → 效率/速度/节省 → 最小改动/简洁 → 可选美化/扩展。
- 当前首阶段产品目标：**code 编程开发系统**。成功是可靠完成真实仓库任务（理解→
  精准编辑→bash/项目验证→测试证据→逐步浏览器/PC 自动化），不是堆功能。
- 模型范围仍只有两个：云端 `deepseek-v4.1-flash`、本地 `qwen4-35b-a3b-ud-iq4_xs`
  经 Strata/OpenAI Responses。不要新增 provider/模型路由/推理引擎。
- 运行时 profile 来自 `apps/slh_app/assets/model_profiles.json`，`SLH_PROFILE`
  可选 `cloud-deepseek-v4.1-flash` / `local-qwen4-35b-a3b-strata`；显式 `SLH_*`
  覆盖默认，未知 profile/缺 endpoint/prompt asset 返回未配置，不静默回公网；
  未设 `SLH_PROFILE` 保留 legacy env。`cloud_strong.v1` 是提示资产固定版本。
- 本地 Qwen 摘要默认开启获用户批准（2026-12-20；`SLH_SUMMARY=0` 可关）；低层
  `ContextStrategyConfig` 默认仍安全关闭。A/B 证据只有指定语料/一次运行等限制，
  不把旧 gate 当新 code 系统/其他平台的质量背书。

## 3. 硬边界与依赖方向

- 导入防火墙由 `tool/check_architecture.dart` 机器检查；改动边界须同步 checker、
  architecture 与相关规范，不得弱化检查来让违规消失。
- `slh_domain` 纯 Dart：零 Flutter、IO/网络/数据库/厂商依赖；`slh_contracts` 只
  depends domain 与三个接口（PromptAssembler/ContextManager/ModelGateway），不要
  新增万能抽象层。业务规则在 domain/contracts/adapters，不在 UI。
- `slh_adapters` 纯 Dart；`agentic_harness` 只能由
  `packages/slh_adapters/lib/src/harness/**` 导入在内部，绝不暴露 vendor 类型到
  公共 API/domain/UI/app/tests；不修改/不 fork vendor 源码。
- 唯一 FFI 窄例外（ADR 0007）：仅 `packages/slh_adapters/lib/src/platform/**` 可导入
  `dart:ffi`/`package:ffi`（当前 `win32_job.dart` 的 Win32 Job Object 绑定与
  `win32_desktop.dart` 的只读窗口枚举/UIA 绑定）；
  `package:win32` 仍只 app DPAPI 使用；不导出 Win32 类型到公开 API。
- `slh_ui` 只依赖 Flutter、material_ui、flutter_riverpod、contracts/domain 及经
  checker 允许的 `highlight_fork 1.1.0`、`flutter_markdown_plus 1.1.0`、
  `markdown 7.4.0`。不创建 HTTP/不直接读 secret/不直接文件 IO；设置通过
  `AppSettingsBackend`、连接通过 `ChatConnection`/provider 注入。
- `apps/slh_app` 是 composition root：真实构建 gateway/connection、读取环境与
  `settings.json`、DPAPI vault、加载 profile/prompt asset；app 可用
  `ffi`/`win32`（`secret_vault.dart` 的 Windows DPAPI 适配）。不把业务规则塞 app。
  （另有 ADR 0007 的 adapters platform 窄 FFI 例外，见上。）
- 仅 OpenAI Responses 与 Anthropic Messages 两协议；本地 Strata 通过 OpenAI
  Responses 兼容端点；不要加第三 provider。只有 ADR 0004 的云端前台有界
  `delegate_task` 是既有子代理例外；本地/loopback/private LAN 强制关闭。
- 不引入依赖/抽象层/数据表/插件空壳只因为“未来可能用”；新依赖须回答当前需求、
  版本/lockfile、许可证与第三方声明。不要 `dependency_overrides`、浮 Git ref、
  改 pub cache 或静默改 vendor。当前不再依赖 `shared_preferences`/
  `flutter_secure_storage` 插件（本机无 Windows Developer Mode 插件 symlink）。
- 运行环境前置：Windows/macOS/Ubuntu 的 future code bash 统一契约；Windows 必须
  MSYS2/Git Bash，缺失时 fail-closed + 修复指引，禁止回退 cmd/PowerShell/WSL。
- 支持目标：Windows 10/11、macOS 27+（仅 Apple Silicon）、Ubuntu 26.04+、Android、
  iOS；HarmonyOS 后续单独确认；Web 不支持/无壳。Windows 通过不代表其他平台；
  未构建/未实测的平台明确写未验证。

## 4. 秘密、持久化与用户数据

- Secret（API key/token）绝不进入 Git、settings.json、日志、prompt、质量报告、
  测试夹具/截图。真实 endpoint/IP 不入库；文档用 `$SLH_*_BASE_URL` 或脱敏占位。
- 当前运行实现：`apps/slh_app/lib/src/local_settings_store.dart` 原子 JSON 存
  主题/profile/非敏感 endpoint/策略；损坏文件不阻止启动。Windows DPAPI vault
  （`secret_vault.dart`，`ffi`+`win32`）加密保存每 profile 密钥，UI write-only/
  不回显、可清除；其他平台 `UnavailableSecretVault` 不落盘、不假装成功。
- 设置后端 `PersistentAppSettingsBackend` 负责真实连接重建；选择 profile 后持久化
  配置覆盖冲突 legacy env，未选过 profile 保留 legacy；env credential 可回退。
- 禁止给 secret 加明文 fallback；不要回显、打印、晒到 error/toString/日志/报告；
  测试只用 fake key；敏感文件/截图脱敏。存储/密钥/权限模型变更先写 ADR。
- 会话消息/历史目前仍只在内存；未确认前不假装持久化/恢复。不要再把 UI 密钥
  write-only 做成“读取并显示”。

## 5. Code 系统（C1+）实施时必须遵守的边界

- **C1/C2/C3、C4 只读观察 + LH-95/LH-96 受控浏览器与 Windows UIA 输入（逐调用审批）、C5a 工作台、C5b 真实模型验证、C5c CLI code-mode、C5d 持久化 checkpoint/restore、LH-2…LH-127 已落地；完整 CUA/截图与 C5 其余项（更高级长任务、子代理等）未实现。** C1
  只读 6 工具/指令 loader/`code_readonly.v1`，C2 edit/write/bash/`code_workspace.v1`，
  C3 `project_checks`/`run_check`/evidence/`code_workspace.v2`，C4
  `browser_snapshot`/`browser_diagnostics`/`browser_accessibility_tree`/`browser_screenshot`/
  `desktop_list_windows`/`desktop_accessibility_tree`（`SLH_OBSERVE=1`，观察模式
  `code_workspace.v10`；`v3`/`v8`/`v9` 为历史），C5a
  `working_set`（`SLH_WORKING_SET_CONTEXT=1` 时有界动态上下文注入，默认关；stablePrefix
  不变）/`restore_file`/设置对话框持久 codeEdit+observe/`code_workspace.v4|v5`（历史）+`v6|v7`（含 checkpoint）/`checkpoint_create|list|restore|delete` 与
  C5b 真实本地 Qwen 端到端证据（quality §4.22，reasoning low override）、C5c 纯 Dart CLI
  `bin/slh_chat.dart` code-mode（`--workspace`/`--code-mode`/`--observe`、版本化 prompt、
  workspace instructions、同一 gateway codeTools；quality §4.23）是基线；
  不得无确认/无任务卡提前实现输入自动化/子代理/后置插件。
- 工具契约 = name/description/typed schema/输出/错误/超时/cancel/permission/
  budget；工具说明与 schema 随工具可用性生灭，不可用/无权限/无平台能力时不注入；
  关闭能力零 prompt/零工具/零调用/零后台（不要假开关/假数据）。
- 文件编辑 read-before-edit + hash/陈旧检测 + exact/最小 patch；路径 canonicalize，
  防 symlink/越界；默认最小权限，审批/deny/红act 在运行时强制，模型不能绕路。
- **统一 bash**：三 PC 同工具语义；Windows MSYS2/Git Bash 前置检测、明确错误。
  Windows 超时不再直接杀：先转当前 workspace 内存后台 job（`bash_1` 等）并返回 id；
  `bash_job`（list/status/wait/kill）供前台 agent 查看/等待/显式终止；Windows 用
  Dart FFI 调 Win32 Job Object（`lib/src/platform/win32_job.dart`，ADR 0007/
  quality §4.33）做显式终止与退出后的树清理；无 PowerShell helper；POSIX 仍直接
  signal；无自动 TTL/跨进程持久化后台 job。
  adapter 管 cwd/timeout/取消/进程树/exit code/输出上限/spill/后台 job/环境清洗；
  不让每个工具自己猜路径转换；不读用户 rc；不静默换 shell；命令输出保留证据。
- **代码诊断**：edit 工具面只读 `code_diagnostics`；Dart 文件/目录或无 manifest
  的默认仍用真实 Dart analyzer `--format machine`（quality §4.34）；LH-24 起非
  Dart 用同一可信 LSP server，等待 didOpen 后首个
  `textDocument/publishDiagnostics`，解析 severity/code/source/message/range，
  min_severity/max_items/timeout 总预算、SHA-256、截断/统计；不写文件、不改
  `_observedHashes`。LH-29 起非 Dart 接受目录/显式文件+目录，no paths 在识别
  非 Dart manifest 的工作区自动选 server 并扫描匹配扩展源文件；一次调用最多
  20 个非 Dart 文件（超限/零匹配 error），多 server/Dart与非Dart混合仍 error；
  LH-30 起多文件在一次 LSP 会话内 initialize 一次、逐文件 didOpen 等首个
  publishDiagnostics（Rust 首个 didOpen 后 quiescent 一次），复用连接直到
  shutdown/timeout；LH-31 新增 opt-in `all_languages:true` 可跨多个非 Dart
  server 分组（显式混合/目录/no paths，Dart 不混组），共享 timeout/max_items/
  输出预算并逐组 fail-closed；默认 false 旧行为不变；见 quality
  §4.51/§4.56/§4.57/§4.58。
- **符号大纲**：edit 工具面只读 `code_symbols`（真实 Dart language server LSP
  `textDocument/documentSymbol`，单 `.dart` 文件；name/kind/range/selection/detail/
  container + sha256；`max_items`/`timeout_ms` 与 ≤12000 字符；不改
  `_observedHashes`/不写文件）；见 quality §4.35。
- **定义/引用导航**：edit 工具面只读 `code_definition` / `code_references`（真实 Dart
  language server LSP `textDocument/definition` / `references`；1-based line/column
  输入、1-based range/selection、目标 workspace 文件 SHA-256、
  `include_declarations`、`max_items`/`timeout_ms`、≤12000 字符；不改
  `_observedHashes`/不写文件）；见 quality §4.36。LH-44 增只读
  `code_implementation`（真实 `textDocument/implementation`，Dart/Go 实测；
  capability 缺失 error、有界 hashed targets、不写文件）；见 quality §4.71。
  LH-45 增 `code_type_definition`（真实 `textDocument/typeDefinition`；Go 实测，
  Dart 测试位置为空）；见 quality §4.72。LH-46 增 `code_signature_help`（真实
  `textDocument/signatureHelp`；Dart 调用点 active 签名/参数/文档实测）；
  见 quality §4.73。
  LH-47 增只读 `browser_screenshot`（headless PNG 临时 artifact，真实 640x480）；
  见 quality §4.74。LH-48 增 `code_call_hierarchy`（prepare + incoming/
  outgoingCalls，gopls 实测）；见 quality §4.75。LH-55 增可选 max_depth 1..3
  多层调用树/节点预算/祖先环保护；见 quality §4.82。
  LH-49 增 `code_document_highlights`（真实 `textDocument/documentHighlight`，
  Dart 实测；text/read/write kinds）；见 quality §4.76。
  LH-50 以真实 TypeScript/pyright 复验新增工具；capability 缺失（TS 无
  callHierarchy、pyright 无 implementation）按门 fail-closed；见 quality §4.77。
  LH-51 增只读 `git_log`（workdir/path/max_items；真实 git 历史）；见
  quality §4.78。
  LH-52 增只读 `git_show`（rev 安全校验；patch/stat、path/workdir）；
  见 quality §4.79。
  LH-53 增只读 `git_blame`（path/start_line/max_items 有界行历史）；
  见 quality §4.80。
  LH-54 为 `browser_screenshot` 增 full_page（CDP 完整可滚动高度，≤16384px）；
  见 quality §4.81。
  LH-55 `code_call_hierarchy` 增 max_depth 1..3（gopls depth2 4 nodes、
  max_items 节点预算/Truncated；depth1 兼容）；见 quality §4.82。
  LH-56 `git_diff` 增可选 `stat_only`（仅 diffstat、旧 patch 行为不变）；
  见 quality §4.83。
  LH-57 增只读 `code_type_hierarchy`（gopls 实测 Speaker subtypes→Cat/Dog、
  Dog supertypes→Speaker；类型层级）；见 quality §4.84。
  LH-58 `browser_screenshot` 增可选 selector（CDP 元素 bounding box；
  `#box` 300x120 实测；与 full_page 互斥）；见 quality §4.85。
  LH-59 增只读 `git_branch_list`（workdir/max_items、current marker/upstream；
  见 quality §4.86）。
  LH-60 修复 selector 非法 CSS 诊断（exceptionDetails→Invalid CSS selector，
  不再误报 no match）；见 quality §4.87。
  LH-61 增只读 `code_selection_range`（gopls selectionRange 嵌套链/max_items；
  见 quality §4.88）。
  LH-62 增只读 `code_folding_range`（gopls foldingRange/max_items/Truncated；
  见 quality §4.89）。
  LH-63 `git_diff` 增可选 `rev` 比较（安全 rev 校验，staged/stat_only 兼容；
  见 quality §4.90）。
  LH-64 `git_branch_list` 增 `include_remotes` 与 detached HEAD 提示；
  见 quality §4.91。
  LH-65 增只读 `git_tag_list`（本地标签/目标短 hash/类型/日期/主题）；
  见 quality §4.92。
  LH-66 增只读 `code_inlay_hints`（gopls 内置 hints 设置、范围/预算/稳定排序；
  见 quality §4.93）。
  LH-67 `git_diff` 增可选 `name_only`（仅路径，与 stat_only 互斥；见 quality §4.94）。
  LH-68 增只读 `git_merge_base`（left/right 安全校验、--all、full hash、max_items；
  见 quality §4.95）。
  LH-69 `git_log` 增可选 `author`/`grep` 过滤（单行≤200、header 显示；
  见 quality §4.96）。
  LH-70 `git_log` 增可选 `since`/`until` 日期过滤（git 原义、单行≤200；
  见 quality §4.97）。
  LH-71 `git_diff` 增可选 `ignore_whitespace`（git --ignore-all-space；
  见 quality §4.98）。
  LH-72 `git_show` 增可选 `name_only`/`ignore_whitespace`（互斥/兼容 rev/path；
  见 quality §4.99）。
  LH-73 多模态：`MessageImage`/`Message.images`（PNG/JPEG/WebP/GIF≤16MiB、
  每消息≤4、仅 user、token 粗估1200/图）；网关/ContextManager/OpenAI Responses/
  Anthropic 图片传导；只读 `read_image`、`browser_screenshot` 自动附 PNG、
  CLI `--image`（单 prompt、最多4）；本地 Qwen 视觉13/13 + 两个真实工具循环；
  见 quality §4.100；桌面 composer 图片选择/预览未实现。
  LH-74 补齐多模态 UI：composer 图片选择（Win32 GetOpenFileNameW；Linux
  zenity/macOS osascript 未实测 fallback）、待发缩略图/移除/错误、图片-only
  发送、用户气泡显示、历史图片复用与 image token composition；
  `ModelProfile.supportsImages`→`ChatConnection.visionEnabled`（本地Qwen true；
  云端 false；`SLH_VISION` 覆盖）；CLI 交互 `/image`/`/images`/`/clear-images`；
  见 quality §4.101。
- **可信自定义项目检查（LH-75）**：`SLH_PROJECT_CHECKS` 进程环境 JSON（≤64KiB、
  ≤64 项；不读工作区）可注册任意语言 `id`/`kind`/`command`/可选 `manifest`；
  严格拒绝未知字段/坏类型/重复或内置冲突 id/控制字符/越界路径，全部 fail-closed。
  manifest 相对本次 `project_checks`/`run_check` 的根或 `workdir`，存在普通文件
  才显示，非文件/symlink 逃出则 error；`run_check` 复用 bash/超时/后台/attempts/
  日志/evidence；未设环境变量旧行为不变；见 ADR 0009、quality §4.102。
- **只读文档链接/代码透镜（LH-76）**：edit 工具面 `code_document_links` 与
  `code_lenses`；真实 `textDocument/documentLink` 与 `textDocument/codeLens`
  （仅在 server 声明 `resolveProvider=true` 时对前 `max_items` 项做
  `codeLens/resolve`）。按扩展名选可信 server；range 1-based、max_items 1..100
  默认50、timeout_ms 1000..60000、输出≤12000、源码 SHA-256；只报告不打开
  链接、不执行 lens command、不输出 arguments/data、不写文件/不改 hash；缺
  server/能力/畸形响应 fail-closed，readonly 集合零暴露；见 ADR 0008 补记、
  quality §4.103。
- **WorkspaceEdit resource operations（LH-77）**：`LspWorkspaceEdit` 分离
  text edits 与 create/rename/delete 资源操作；URI/旧新 URI/options/kind 严格
  解析，畸形/未知 kind fail-closed。`code_rename_preview`/`code_actions` 只读
  报告（有界、不访问目标）；`code_rename_apply` 遇任意资源操作在**任何写入前**
  整体拒绝（不产生部分文本 rename、不改 hash）；不实现资源操作应用/不扩大写
  权限；普通文本 rename 原路径不变；见 ADR 0008 补记、quality §4.104。
- **LSP manifest_files 自动选择（LH-79）**：`SLH_LSP_SERVERS` server 条目可选
  `manifest_files`（1–16 个 workspace 相对 marker 文件、≤240 字符、相对/控制字符
  校验、跨自定义 server 大小写不敏感去重，畸形 fail-closed）；`_detectManifestServer`
  先检查自定义 marker（存在但 server 不可用明确 error），再走既有固定内置 marker。
  `code_workspace_symbols` 省略 path 与 `code_diagnostics` 目录/no paths 自动使用；
  仅存在性检查、不读内容/不改 command 来源，无新工具/prompt/schema/权限。
  见 ADR 0008 补记、quality §4.106。
- **只读 LCOV 覆盖率汇总（LH-84）**：edit 工具面只读 `coverage_summary(path,
  max_files)`；解析 workspace 内已有 LCOV `SF`/`DA`/`BRDA`（≤8MiB，最多5000
  文件），行列 hit 取最大去重、按最差行覆盖率排序，输出 totals/文件摘要/≤12
  uncovered line samples，max_files 1..100 默认20、输出≤12000；不运行测试/覆盖率
  工具、不打开 SF 源文件、外部路径脱敏、畸形 fail-closed；readonly 集合不暴露；
  无新依赖/prompt；新 `coverage_lcov.dart`；见 quality §4.110。
- **Go coverprofile 覆盖率（LH-85）**：`coverage_summary` 首非空行 `mode:` 时按
  Go coverprofile 解析（`set`/`count`/`atomic`）：严格块
  `name.go:line.col,line.col numStmt count`、bounds/statements/count 校验、空/畸形
  fail-closed、同 range 去重、≤5000文件；输出 `format: go coverprofile`、
  `statement coverage` hit/found%、最差 statement 优先排序、每文件≤8个
  `uncovered_blocks`；路径只作标签不打开/不运行 Go、外部路径脱敏、≤8MiB；
  `coverage_summary` description 698 字符（+125，约31 token 本地粗估）、无新
  工具/schema/依赖；新 `coverage_go_profile.dart`，真实 `go test -coverprofile`
  测试；见 quality §4.111。
- **Python coverage.py JSON（LH-86）**：`coverage_summary` 首非空 `{`/`[` 时
  走 `coverage_python_json.dart`：严格 JSON/对象/files 非空≤5000/summary 对象、
  num_statements/covered_lines 必填 int≥0 且 hit≤found、可选 branches 校验、
  missing_lines 可选 List<int≥1> 去重排序；输出 Python header、
  `format: coverage.py JSON`、statement/branch coverage、最差 statement 排序
  文件行、≤12 `uncovered_lines`；外部路径脱敏、≤8MiB、不打开/不运行 Python；
  description 698→852 字符（+154，约39 token 本地粗估）、无新工具/schema/依赖；
  新 `coverage_python_json.dart`，真实 `coverage run --branch` + `coverage json`
  测试与 10 个非法 JSON 用例；见 quality §4.112。
- **Istanbul coverage-final.json（LH-87）**：`coverage_summary` JSON 分派识别
  Istanbul（顶层非 `files` map 且文件值含 `statementMap`/`branchMap`/`s`/`b`）；
  `coverage_istanbul_json.dart` 严格 statementMap/s 区间与 branchMap/b 成对/计数
  校验、≤5000文件、区间合并推导 line hit/found 与≤12 uncovered_lines、分支 arm
  coverage、外部路径脱敏；专用 header/`format: istanbul JSON`，仍只读/≤8MiB/
  12000/不打开 JS/TS 源文件；description 852→1045 字符（+193，约48 token本地
  粗估）、无新工具/schema/依赖；新 `coverage_istanbul_json.dart`，1 个多文件
  fixture 测试（6/10 行、1/4 分支、3 文件、外部路径脱敏）与 9 个非法结构；见
  quality §4.113。
- **coverage_summary UTF-8 BOM 修复（LH-88）**：共享入口对
  `utf8.decode(bytes)` 的文本仅剥离一个前导 `\ufeff`，再用于 Go/JSON/LCOV 格式
  分派与 parser；LCOV/Go/Python JSON/Istanbul JSON 带 BOM 均可正确解析，报告
  SHA-256 仍按原始 bytes；BOM 后非法内容仍 fail-closed；description/schema/依赖
  不变（R1 +0），新增四格式 BOM 回归，见 quality §4.114。
- **工作区符号多语言分组 all_languages（LH-89）**：`code_workspace_symbols`
  新增 opt-in bool `all_languages`（默认 false；与 path 互斥）：扫描 workspace
  源文件，每个有匹配文件的可信 server 取首个 seed，按 displayName/id 排序后
  顺序调用既有单-server 逻辑，共享总 max_items/timeout/≤12000 输出；每组一
  个 seed/独立 session，组间 item/output 预算耗尽时明确 Truncated，末尾
  Summary 总 shown/已运行组数/总组数。description 824→1019 字符（+195，约49
  token本地粗估）与 1 个 bool schema；无新工具/依赖/prompt；双 fake server
  测试（2 groups、max_items=1 只跑第一组、path/非 bool 拒绝）；见 quality §4.115。
- **run_check flaky retry 标记（LH-90）**：正常最终路径
  `flaky = passed && attempts.length > 1`；evidence JSON 总是带 `flaky` bool
  （单次 pass/fail=false，重试成功=true；background 分支不加假值）；仅 flaky
  时 human 输出 attempts 行后写
  `flaky: true (passed on attempt N after N-1 failing attempt(s); per-attempt
  evidence retained)`；不改 attempts 循环/退出码/summary/日志；`run_check`
  description 926→1028 字符（+102，约26 token 本地粗估）；既有真实 flaky pytest
  retry 与 pass/fail evidence 测试扩展断言；见 quality §4.116。
- **all_languages 真实 Dart+Go 验证（LH-91）**：仅新增测试（生产实现/R1/schema
  不变）：临时 workspace 含 `go.mod`+`main.go`（Widget/Greet）与
  `lib/app.dart`（WidgetDart）；本机安装 gopls/dart 时（本机可用）
  `code_workspace_symbols {'query':'Widget','all_languages':true}` 真实调用
  两个 LSP，断言多语言 header、2 groups、`groups: Dart (lib/app.dart), Go
  (main.go)`、两组 seed header/workspace search、WidgetDart/Widget、Summary、
  ≤12000；工具链缺失则跳过；见 quality §4.117。
- **coverage_summary 报告上限 8 MiB（LH-92）**：`coverage_lcov.dart` 共享上限
  `maxCoverageReportBytes = 8*1024*1024`（原2MiB），`coverageSummary` 声明
  长度/实际 bytes 两处检查改用新常量，description `>2 MiB`→`>8 MiB`（同长度
  R1 +0）；仍 canonical/containment/UTF-8/BOM/字段/5000文件/max_files/12000
  预算不变；有效 >2MiB（`VER:` 填充 `x` 约2MiB+100 + SF/DA）LCOV 测试成功
  line1/2；超限用例改 8MiB+1 仍拒绝；无新工具/schema/依赖；见 quality §4.118。
- **Cobertura XML 覆盖率（LH-93）**：`coverage_summary` 首非空 `<` 走
  `coverage_cobertura_xml.dart` 受限 XML 扫描：不依赖 xml 包、拒绝 DTD/注释/
  CDATA/PI 以外的 `<!`、未知/畸形实体、重复属性/错配/未闭合标签、嵌套>64；
  提取 `<class filename>` 下 `<line number hits [condition-coverage="P% (hit/found)"]>`，
  filename 非空/number≥1/hits≥0/0≤branch hit≤found，行 hits 最大值、branch 按
  (file,line) 取最大 tuple、未覆盖行排序；只允许 `<line>` 在 class 内，需
  `<coverage>` 根和 class；路径脱敏不打开源文件。输出 Cobertura header/
  `format: cobertura XML`/line+branch coverage/最差排序/≤12 uncovered/max_files/
  12000，≤8MiB/BOM 等沿用；description 1045→1214 字符（+169，约42 token本地
  粗估），无新工具/schema/依赖；真实 Python `coverage xml` 验证 + 11 个畸形
  XML 用例 + `&amp;` 路径成功；format136/arch72；见 quality §4.119。
- **Cobertura XML 边界/BOM 回归（LH-94）**：仅测试扩展（生产/R1/schema/依赖
  不变）：BOM 测试 cases 增加 `coverage.xml`（`\ufeff<?xml... coverage/class/line`）
  并断言 Cobertura header/bytes 不变；非法输入测试追加合法单引号/属性逆序/
  注释伪 coverage/PI 伪 data/condition-coverage='50% (0/2)' XML，断言
  line1/2 (50.0%)、branch0/2 (0.0%)、uncovered_lines=2；见 quality §4.120。
- **逐调用审批 seam + browser_interact 切片 A（LH-95）**：用户确认 C/AB 都做/
  全部授权后实现。domain `SlhInputApprovalBroker`（单活动 handler/请求；无
  surface/取消/重叠/异常/dispose 均结构化拒绝，不缓存审批）；`browser_interact`
  仅在 edit+observe+`SLH_BROWSER_INTERACT=1` 暴露（v11 prompt），读取 http(s)
  URL+1..8 click/fill/press，先通过 broker 等用户逐次批准；denied/no surface
  不启动浏览器、零 HTTP 请求。批准后隔离 headless：click 中心、fill 聚焦/
  Ctrl+A/Input.insertText（密码/敏感/只读/disabled 拒绝）、press Enter/Tab/
  Escape；每步后同 origin 检查（跨域停剩余动作返回错误）、timeout 1000..30000
  默认20000 含启动、finally 关闭 CDP/进程/profile；≤12000 AX outline/无截图。
  UI `ChatState.pendingInputApproval`+inline panel 批准/拒绝（每调用一次）；CLI
  交互终端 y/yes/批准/同意 才批准，非交互/prompt 单条不暴露；取消/异常清面板。
  gateway `_toolDetail` 把 fill text/desktop value 脱敏为 `<redacted: N chars>`。
  新 domain/app 文件；新增/扩展 13 tests（315 total：domain45/contracts2/
  adapters210/UI33/app25），format141/arch74；R1 gate 开启时 browser_interact
  description 831 chars（约208 token 本地粗估）+ v11 stable 前缀 +841 chars
  （约211 token 本地粗估），默认 gate 关闭零新增注入；无新依赖；见 quality §4.121。
  - **Windows UIA desktop_interact 切片 B（LH-96）**：与 LH-95 共用 broker/审批面/v11
  prompt；`SLH_DESKTOP_INTERACT=1` + `SLH_DESKTOP_ALLOWLIST`（逗号分隔进程名≤64项，
  大小写不敏感/去重，畸形整体空→不暴露）；显式可见 hwnd+至少一个精确
  automation_id/name/class_name/control_type，AND 匹配、唯一且未截断；先审批，
  再重验 hwnd/process/title；仅平台 UIA InvokePattern.Invoke 或
  ValuePattern.SetValue（value 0..2000 no NUL、非 password/readOnly）；
  disabled/offscreen/歧义/缺失/预算截断/模式不支持 fail-closed；无原始键鼠坐标，
  no retry；value 脱敏 `<redacted: N chars>`；COM 释放在 finally，20s isolate
  timeout。`win32_desktop.dart` 新增 Win32UiaTarget/Win32UiaLookup/findWin32UiaTargets/
  performWin32UiaAction/COM session；新增 description 951 chars（约238 token
  本地粗估；gate 开且有 allowlist 才注入）；真实 Win32 探针 BUTTON Invoke→
  `Invoked 1`、EDIT SetValue→`Edit=UIA hello`；拒绝零动作/错 allowlist 零审批/
  歧义 found2/缺失 found0；319 tests（adapters214）、format143、arch74；见 quality §4.122。
  - **browser_interact 验收加固（LH-97）**：仅测试/文档（生产/R1/schema/依赖不变）：
    测试页 #name 初始 value=old，既有真实 click/fill/Tab/Save 仍得到 title/AX
    Ada Lovelace/saved Ada Lovelace（证明 Ctrl+A 替换旧值）；新增真实 headless
    tests：非法 CSS `#bad[` 与不存在 `#missing` 报错且后续动作未执行；`#hang`
    页面 `while(true)` 在 timeout_ms=1000 下 1s 内返回 timed out/已关闭临时浏览器；
    跨域专用最小页保持停止剩余动作。320 tests（adapters215）、format143/arch74；
    见 quality §4.123。
  - **desktop_interact 敏感/只读/禁用控件真实测试（LH-98）**：仅测试/文档（生产/
    R1/schema/依赖不变）。临时 Win32 探针新增 password EDIT (ES_PASSWORD=0x20,
    automation_id 105)、read-only EDIT (ES_READONLY=0x0800, id106)、disabled BUTTON
    (WS_DISABLED=0x08000000, id107)；真实测试 password 审批前拒绝 approvals0、
    read-only 批准后平台 CurrentIsReadOnly 拒绝 approvals1、disabled 审批前拒绝；
    原真实 Invoke/SetValue（改 automation_id 102）保持。offscreen 真控件尝试未稳定
    标记，未计入证据。321 tests（adapters216）、format143/arch74；见 quality §4.124。
  - **UIA lookup 节点预算修复（LH-99）**：`_Win32UiaSession.lookup` 原只在
    depth<maxDepth 分支扣减 maxNodes，depth==maxDepth 的叶节点可超额访问；
    改为 visited 计数每次访问+1、达到 maxNodes 即 truncated break，子节点收集
    按 childBudget 限保留数，超预算 child 先取 next sibling 再 Release。真实探针
    测试 maxDepth1/maxNodes3 查后部 Disabled action → truncated true/matches空
    （旧实现会匹配）。观察：第一版修复先 Release 再取 sibling 导致定向测试
    Windows isolate 崩溃，改为先取后释放后 5 tests 通过；321 tests/format143/
    arch74；见 quality §4.125。
  - **browser_interact 最终输出填值脱敏（LH-100）**：修复成功结果 final URL/
    title/AX 可反映 fill 原文。成功路径构建本次 fill 原文/查询与组件编码/+变体
    集合（去重/长度降序），单 regex 一次性替换为 `<redacted>` 于 finalUrl、
    finalTitle、AX name；R1+0 无新 schema/prompt/依赖。真实成功测试现断言
    title `<redacted>`/`saved <redacted>`且输出无 `Ada Lovelace`，actions4/4；
    321 tests（adapters216）、format143/arch74；见 quality §4.126。
  - **同源 query 编码脱敏真实 E2E（LH-101）**：仅测试/文档。本地 `_searchPage`
    GET 表单 #q/#go；真实 fill Ada Lovelace+click submit；服务端确认收到解码后
    Ada Lovelace；工具输出 `/search?q=<redacted>`、`title: Results for <redacted>`、
    `results for <redacted>`，不含原文/`Ada+Lovelace`/`Ada%20Lovelace`；2/2 actions；
    322 tests（adapters217）、format143/arch74；见 quality §4.127。
  - **desktop_interact 最小化窗口显式拒绝（LH-102）**：探索发现最小化窗口的子
    控件 UIA `CurrentIsOffscreen` 仍 false、Invoke 能成功；新增窄 FFI user32
    `IsIconic` 绑定及 `isWin32WindowMinimized`，`_desktopInteract` 审批前/批准后
    两处 guard：返回 minimized/no action，不恢复/激活/审批/UIA动作。真实探针
    `minimized`（ShowWindow6）测试 error minimized/no action/approvals0；323 tests
    （adapters218）、format143/arch74；见 quality §4.128。
  - **共享 bash 临时脚本并发碰撞修复（LH-103）**：LH-102 compact 全量门禁捕获
    真实失败（test_failure_parser node-test 脚本实际为 gradle test→exit127）；
    Windows `_runBash` script名 pid+微秒可碰撞，并发第二个命令覆盖第一个。
    追加 `Random.secure().nextInt(0x100000000)` nonce（dart:math）；新 Future.wait
    16 bash 唯一输出回归，旧命名 i3 得到 i4，修复后通过；不动 bash 语义/锁。
    最终324 tests（adapters219）、format143/arch74；见 quality §4.129。
  - **desktop_interact 批准后最小化竞态真实测试（LH-104）**：仅测试/文档。测试导入
    dart:ffi，仅用 user32 ShowWindow(hwnd,6) 操作临时探针；broker handler 在
    返回 approved 前最小化窗口，desktop_interact invoke → error minimized after
    approval/no action、approvals1、UIA tree 无 Invoked；覆盖 LH-102 第二 guard。
    325 tests（adapters220）、format143/arch74；见 quality §4.130。
  - **bash 大输出 spill 文件并发碰撞修复（LH-105）**：仅时间戳命名的 spill
    日志同样会被并发覆盖。共享 Random.secure 实例改名 `_bashTempRandom`，spill
    文件名加32位 nonce；新 Future.wait 12 大输出 bash 回归，旧命名真实 i0 spill
    读到 i6 内容，修复后12路径互异且各含自身 parallel-large-$i；finally 清理
    自身临时 spill；326 tests（adapters221）、format143/arch74；见 quality §4.131。
  - **run_check evidence 文件名防碰撞（LH-106）**：evidence base 原为 check id+
    ISO 时间戳可并发覆盖；追加复用 `_bashTempRandom` 的32位 nonce，保留
    sanitize/时间戳/文件名后缀/内容。新 Future.wait 2 run_check（node-test）
    断言 evidence 路径互异且存在；旧命名本机单次未复现碰撞，按代码审计加固；
    327 tests（adapters222）、format143/arch74；见 quality §4.132。
  - **checkpoint id 并发碰撞加固（LH-107）**：checkpoint_create id 原仅 UTC
    微秒（跨进程可同目录覆盖），baseId 加共享 Random.secure 32位 nonce；存在
    fallback 改基于 baseId 且不再累积；新8并行 checkpoint_create id 互异/逐一
    delete 清理回归（不冒充稳定复现旧跨进程竞态）；328 tests（adapters223）、
    format143/arch74；见 quality §4.133。
  - **performWin32UiaAction 平台边界最小化保护（LH-108）**：在创建 UIA session
    前与 lookup 后、pattern动作前各检查 IsIconic，抛 Win32ObservationException
    minimized/no action；不改只读 findWin32UiaTargets。真实最小化探针直接调用
    platform perform 被拒且 UIA tree 无 Invoked；329 tests（adapters224）、
    format143/arch74；见 quality §4.134。
  - **desktop_interact 批准后窗口标题变化真实测试（LH-109）**：仅测试/文档；测试
    用 package:ffi toNativeUtf16+user32 SetWindowTextW helper 改探针标题；broker
    批准前改标题 → desktop_interact error `changed identity after approval`/
    no action、approvals1、UIA tree 无 Invoked；330 tests（adapters225）、
    format143/arch74；见 quality §4.135。
  - **审批等待中 dispose/cancel 后迟到批准拒绝（LH-110）**：domain broker request
    在 await handler 后检查 `_disposed`→denied broker_disposed、cancel.isCancelled→
    denied cancelled，再做 approved/deny 标准化；防取消/dispose 后迟到 approved
    仍执行输入。新 domain 单测 pending+dispose/cancel 后 complete approved 均拒；
    331 tests（domain46/adapters225）、format143/arch74；见 quality §4.136。
  - **UI 新会话清理 pending approval（LH-111）**：ChatController.startNewSession
    首先 `_settlePendingApproval(denied('new_session'))` 再 activeCancel.cancel/
    重置；修审批 pending 时新会话旧 stream 挂起/面板未清。新 UI fake gateway
    测试 await turn 完成、decision denied（cancel 规范化 cancelled）、面板 null、
    entries empty、broker handler cleared；332 tests（domain46/adapters225/UI34）、
    format143/arch74；见 quality §4.137。
  - **审批 handler 清除/替换后迟到批准拒绝（LH-112）**：domain broker 新
    `_surfaceGeneration`，setHandler/clearHandler(identity) 递增；request 捕获
    generation，await 后 disposed/cancelled 检查后验证 generation 与 handler
    identity，异则 denied approval_surface_closed。新单测 pending clear 后迟到
    approved 拒绝；333 tests（domain47/adapters225/UI34）、format143/arch74；
    见 quality §4.138。
  - **新会话 pending approval 无 cancel-token 回归（LH-113）**：仅测试/文档。
    ApprovalGateway 增 forwardCancel(默认true)；新 forwardCancel:false 测试模拟
    真实工具 broker.request 不传 cancel，startNewSession 主动 settle new_session
    后 await turn 完成、denied new_session、面板清/entries空/handler清；临时移除
    LH-111 settle 后测试 15s 外部 timeout 未完成/exit124，恢复通过。334 tests
    （UI35）、format143/arch74；见 quality §4.139。
  - **审批结算清理/旧 stream 所有权（LH-114）**：`_settlePendingApproval` 完成后
    清 `_pendingApprovalDecision=null`；send finally 仅 `_activeAssistantId ==
    assistantId` 时才 settle stream_ended，防旧 stream 误结算新 pending。新跨会话
    立即再审批测试（等待 broker 释放后）approvals[old denied new_session, new true]；
    335 tests（domain47/adapters225/UI36）、format143/arch74；见 quality §4.140。
  - **真实 offscreen UIA 目标拒绝（LH-115）**：探针移除 EDIT WS_VSCROLL 并新增独立
    SCROLLBAR；真实 UIA 树 UpPageButton offscreen=true；desktop_interact 以
    automation_id UpPageButton invoke → offscreen no action、approvals0（审批前
    拒绝）；336 tests（adapters226/UI36）、format143/arch74；见 quality §4.141。
  - **browser_interact URL 审批边界（LH-116）**：URL ≤2048字符/无 ASCII控制
    字符；schema maxLength2048；approval target `_singleLine(uri.toString())`；
    校验 post-trim，长 URL/换行在审批前拒绝 approvals0。description不变/无依赖；
    336 tests（adapters226/UI36）、format143/arch74；见 quality §4.142。
  - **只读浏览器观察 URL 边界一致化（LH-117）**：共享 `_hasAsciiControl`；4工具
    snapshot/diagnostics/screenshot/accessibility_tree URL trim后 ≤2048/无ASCII
    控制字符，schema maxLength2048；原 http(s) 校验/ro行为不变。新遍历4工具
    超长/换行 pre-launch 拒绝 + schema 断言测试；337 tests（adapters227/UI36）、
    format143/arch74；见 quality §4.143。
  - **desktop_interact 审批显示字段有界化（LH-118）**：_boundedApprovalField=
    singleLine+clip；审批 target 标题200/进程名120；matched UIA name/id/class120；
    reason120；selector/动作/匹配不变。真实长标题5000探针 request.target <400、
    含'T'*200不含201、denied零动作；338 tests（adapters228/UI36）、format143/
    arch74；见 quality §4.144。
  - **browser_interact 可选审批后截图（LH-119）**：schema 可选 bool screenshot
    （默认 false）；true 只允许无 fill 的 click/press 计划，审批 plan 含抓一张
    PNG；批准后 Page.captureScreenshot→有界 PNG≤16MiB/≤16384px→唯一临时文件
    interact_*、输出 path/bytes/width/height/sha256 并附 MessageImage；默认
    文本不变。description831→1056 chars(+225≈56 token本地粗估)+bool schema；
    新真实 click+screenshot 测试（artifact/image=PNG）+2 invalid cases（非bool/
    fill 组合零审批）；339 tests（adapters229/UI36）、format143/arch74；见 quality §4.145。
  - **浏览器观察截断代理对安全（LH-120）**：_clipObservationText 在 maxChars-1
    为 high surrogate 时 end减1，不拆 emoji/补充平面字符；_clipObservationWithNotice
    head 与 browser_snapshot DOM max_chars 均改用安全 helper；原直接 substring
    在真实 emoji 页 max_chars1001 曾产生 unpaired surrogate，修复后1000..1003全过；
    340 tests（adapters230/UI36）、format143/arch74；见 quality §4.147。
  - **工作区只读工具截断代理对安全（LH-121）**：新 `_clipUtf16Head/Tail`；
    bashCommandSummary/_singleLineClip/working_set context 用 head helper；
    _clipBashOutput head/tail 安全并按实际截断长度计 omitted；working_set 真实
    goal=😀*1000 + maxChars500..510 无孤立 surrogate/≤limit/truncated notice测试；
    341 tests（adapters231/UI36）、format143/arch74；见 quality §4.148。
  - **剩余截断路径代理对安全（LH-122）**：ToolOutputTruncator head/tail 安全且
    marker按实际长度；language_server_client stderr缓冲500摘要；test_failure_parser
    240摘要；workspace_read_only_tools 搜索preview/ bash spill/show、failure hints、
    evidence clip、symbols query 用 safe head/tail。truncator真实 '😀'*300结果
    ≤300/含已截断/首尾完整emoji/无孤立surrogate测试；342 tests（adapters232/UI36）、
    format143/arch74；见 quality §4.149。
  - **截断审计收尾（LH-123）**：win32_desktop `_windowTitle` 300上限遇 high
    surrogate end--；slh_quality.dart answer4000摘要用本地安全 head；其余grep
    命中审计为safe helper内/newline前/ASCII hash/tab/edit offset不改语义。真实探针
    title 'A'+'😀'*250 → listWin32Windows title≤300/无孤立surrogate/A😀开头/
    😀结尾/150 runes；343 tests（adapters233/UI36）、format143/arch74；见 quality §4.150。
  - **只读浏览器截图 artifact 文件名并发唯一化（LH-124）**：normal/element/full
    三路径名加 Random.secure 32bit nonce；4并发真实 browser_screenshot(360x240)
    各自成功/文件存在/名匹配/路径集合4；临时文件清理；344 tests（adapters234/
    UI36）、format143/arch74；见 quality §4.151。
  - **browser_interact 截图失败/超时清理（LH-125）**：_runApprovedBrowserInteract
    新增 onScreenshotSaved 回调登记已写临时 PNG；_browserInteract 失败/超时
    markFailed 删已登记path，晚到回调见failed立即删自身path；成功保留artifact；
    真实成功 screenshot 测试重跑；344 tests（adapters234/UI36）、format143/
    arch74；见 quality §4.152。
  - **截图失败清理 tracker 可测化（LH-126）**：新
    screenshot_artifact_tracker.dart `ScreenshotArtifactTracker`（record/
    markFailed/isFailed；失败终止态晚到record即删自身path）；observation_tools
    改用 tracker 状态不变。新2确定性测试：成功保留artifact；失败清pending+
    晚到record删+缺失path/重复markFailed容错。新Dart文件使arch74→75；
    346 tests（adapters236/UI36）、format143/arch75；见 quality §4.153。
  - **browser_interact 审批前浏览器可用性预检（LH-127）**：参数校验后、审批前
    resolveBrowserExecutable(override:browserPath)==null → error 安装或设置
    SLH_BROWSER_PATH/no approval requested，零审批；新 missing-browserPath 测试；
    原真实审批动作测试重跑；347 tests（adapters237/UI36）、format145/arch75；
    见 quality §4.154。

- **CompletionItem resolve（LH-83）**：非 Dart `completionItem` 能力增加
  resolveSupport；`LspCompletionItem` 解析 documentation（string/MarkupContent）与
  additionalTextEdits 计数（畸形 fail-closed）；`readCompletion(maxResolutions)`
  仅在 `completionProvider.resolveProvider=true` 时对前 max_items 项发只读
  `completionItem/resolve`，非对象 fail-closed；输出 `documentation=`/
  `additional_edits=N`，不输出 data/额外编辑文本、不应用/写文件；见 ADR 0008
  补记、quality §4.109。
- **documentLink resolve（LH-81）**：`readDocumentLinks(maxResolutions)` 仅在
  `documentLinkProvider.resolveProvider=true` 时对 target 缺失的 link 按序发只读
  `documentLink/resolve`（≤max_items），仅接受对象结果；补 target/tooltip 元数据，
  data 不输出，仍不打开/抓取 target；header 改为 never opened or fetched；
  无 provider 仍 `(none)`；见 ADR 0008 补记、quality §4.108。
- **CodeAction resolve（LH-80）**：非 Dart 初始化能力新增 `codeAction.dataSupport`
  与 `resolveSupport.properties:[edit,command]`；`readCodeActions(maxResolutions)`
  仅在 `codeActionProvider.resolveProvider=true` 时对 edit/command/资源操作全空
  的 action 按序发只读 `codeAction/resolve`（≤max_items），对象结果重新解析，
  否则 fail-closed。resolve 仍只预览、不执行 command/不应用 edit、不回显
  arguments/data；见 ADR 0008 补记、quality §4.107。
- **自定义检查 test_filter_template（LH-78）**：`SLH_PROJECT_CHECKS` 的
  `kind:"test"` 自定义项可带可选 `test_filter_template`（单行≤4096、无控制字符、
  恰好一个 `{filter}`；非 test/坏类型/畸形 fail-closed）；`run_check.test_filter`
  用既有 `_bashSingleQuote` 替换占位符，仍按单参数处理，无模板仍拒绝，不给
  filter 仍用原 `command`；evidence 记录展开后的 `executed_command` 与原
  `test_filter`；不引入自动摘要/coverage/新权限；见 ADR 0009 补记、
  quality §4.105。
- **补全/重命名预览（LH-23/25 起多语言）**：edit 工具面只读
  `code_completion` / `code_rename_preview`；两者按 path 扩展名选择可信 LSP
  server（内置 Dart/Go/C/C++/Rust/Python/TypeScript 或 `SLH_LSP_SERVERS`）；
  completion 真实 `textDocument/completion`（Dart 先发 documentSymbol barrier）；
  rename 真实 `textDocument/rename` 仅预览 WorkspaceEdit，**不应用/不写文件**；
  `.dart` new_name 保持 Dart 标识符校验，其他语言非空/≤200/无空白或控制字符；
  label/kind/detail/insert、files/edits/newText、SHA-256、`max_items`/`timeout_ms`、
  ≤12000 字符；不改 `_observedHashes`；见 quality §4.37/§4.50/§4.52。
- **受控重命名应用（LH-25 起多语言）**：edit 工具面可写 `code_rename_apply`
  （readOnly=false；按扩展名选可信 LSP server；只应用真实 LSP rename 的 text
  edits；所有受影响文件先 read_file 且 hash 匹配、source hash 一致、
  `_canonicalExisting` containment、UTF-16 range 校验/倒序 apply、`_atomicWrite`、
  read-back、失败回滚、`_originals` 供 restore_file、成功后更新 observed hash；
  不支持 resource ops/任意 WorkspaceEdit）；见 quality §4.38/§4.52。
- **工作区符号搜索**：edit 工具面只读 `code_workspace_symbols`（LH-23 起可选
  workspace 相对 `path` 选择非 Dart LSP server 并作为 didOpen seed + 有界
  documentSymbol barrier；LH-28 起省略 path 按 pubspec/go.mod/Cargo.toml/Python
  manifests/tsconfig/C/C++ manifests 固定优先级自动选 server 并自动选集浅层
  seed，全部缺失回退 Dart；已识别 manifest 但 server 不可用时 fail-closed；
  真实 LSP `workspace/symbol`，query trim/≤300、
  `max_items` 1–100、timeout_ms 1000–60000；kind/name/container/range/相对路径 +
  目标与 seed 查询时 SHA-256；Summary/截断 ≤12000 字符；readonly 不暴露/不写文件/
  不改 `_observedHashes`）；见 quality §4.39/§4.50/§4.55。
- **格式化（LH-25 起多语言）**：edit 工具面 `code_format`（可写；按扩展名选
  可信 LSP server；真实 LSP `textDocument/formatting`；`dry_run` 预览无需 read/
  不写/不改 hash；apply 需 read_file+hash、写入前复核、`_atomicWrite`、read-back、
  `_originals` 供 restore_file、更新 observed hash；Dart 等 analyzerStatus idle）；
  见 quality §4.40/§4.52。
- **Code Actions 预览**：edit 工具面只读 `code_actions`；LH-24 起按 path 扩展名选
  可信 LSP server（Dart 等 analyzerStatus idle；非 Dart 等首个
  publishDiagnostics 后传 context）；真实 LSP `textDocument/codeAction`；
  path+1-based line/column、可选 end_line/end_column/max_items/timeout_ms；
  输出候选 title/kind/preferred/edits/files/command、Summary/截断 ≤12000 字符；
  **不应用 edit/command**、不写文件、不改 `_observedHashes`；见 quality §4.41/§4.51。
- **Git worktree 隔离**：edit 工具面 `worktree_list`（只读）/`worktree_create` /
  `worktree_remove`；workspace 必须为 git top-level；name slug；固定
  `.slh-worktrees/<name>` + 新分支 `slh/<name>`；remove 无 --force（dirty 拒绝）
  且保留 branch；`_gitCapture` 参数数组/固定 cwd/无 shell/30s；`.slh-worktrees`
  加入搜索忽略、必要时追加 `.git/info/exclude`；不自动 merge/commit/push；
  见 quality §4.42。
- **worktree 内检查**：`project_checks` / `run_check` 可选 `workdir`（workspace
  相对目录，默认根；`_canonicalExisting` containment/symlink、必须目录）；从该目录
  发现检查并 `_captureBash(workdir: …)`，normal/background evidence `cwd` 指向它；
  默认行为兼容；不修改 git_status/git_diff/checkpoint/working_set；见 quality §4.43。
- **run_check 结构化测试摘要（LH-32）**：新增内部 `test_failure_parser.dart`，
  仅 `kind==test` 且内置 id（dart-test/python-pytest/go-test/rust-test）解析；
  failed_tests/counts 为 best-effort、unknown→null（Node 自定义脚本仍靠原
  failure_hints）。run_check evidence 加可选 `test_summary`，输出加
  `test_summary:`/最多6个 `failed_tests:`；不改 exit code/attempts/timeout/
  background/原 JSON；见 quality §4.59。LH-33 扩展 node-* 且 kind 含 test 的
  Node/JS 输出：Jest `Tests:`+`●`、Vitest `Tests`+`FAIL`、Node spec/TAP
  `ℹ/#`+`✖/not ok`；其它 reporter 仍 null；见 quality §4.60。LH-36 新增
  dotnet-test 英文/中文计数与 xUnit 失败名摘要；见 quality §4.63。LH-34 的
  `test_filter`（trim 非空≤300、拒绝控制字符）只允许四个内置 test check：以
  POSIX 单引号 argv 追加 dart -n/flutter --plain-name/pytest -k/go -run/cargo
  filter；LH-37 增至 dotnet-test `--filter`、maven-test `-Dtest=`、gradle-test
  `--tests`（共7个内置 test id）；其它 check error；evidence 加
  executed_command/可选 test_filter；见 quality §4.61/§4.64。LH-38 从 package.json
  脚本体识别 node --test/Jest/Vitest，经 npm（`--` 转发）或 pnpm（不加 `--`）
  追加 `--test-name-pattern=`/`-t`；yarn/bun/未知脚本 error；新增
  nodeManager/nodeScriptBody 内存元数据；见 quality §4.65。LH-39 每个 capture
  attempt 写独立 stdout/stderr log + attempts[i].test_summary，retry 时 human
  输出 attempt N summary（顶层仍最终）；见 quality §4.66。LH-40 在 ignored
  `.local` 用真实 Maven 3.9.11/Gradle 9.9.4 验证 maven-test/gradle-test
  filter pass/fail（Gradle 需 9.9.4 配 Java 25）；见 quality §4.67。LH-41 增
  maven-test/gradle-test 失败计数与失败名 test_summary（en/zh 无关；pass-only
  默认输出无计数→null，Gradle task 行不误匹配）；见 quality §4.68。LH-42 发现
  根/build 已配置 CTestTestfile（multi-config 加 `-C Debug`），ctest-test test_filter
  用 `-R <quoted>`，description/错误更新；真实 CMake fixture 验证；CTest summary
  未实现；见 quality §4.69。LH-43 增 CTest 计数/失败名 test_summary（pass/fail/
  mixed，真实 CTest 输出验证）；见 quality §4.70。
- **project_checks 生态（LH-35）**：根 .sln/.csproj/.fsproj/.vbproj → dotnet-test
  `dotnet test`（source 排序首文件名）；根 pom.xml → maven-test `mvn -q test`；
  根 build.gradle.kts（优先）/build.gradle → gradle-test，gradlew →
  `./gradlew test`，仅 gradlew.bat → `./gradlew.bat test`，否则 `gradle test`；
  只做根 manifest 发现，不改 run_check/test_filter/摘要解析；见 quality §4.62。
- **worktree Git 只读**：`git_status` / `git_diff` 可选 `workdir`（workspace 相对目录，
  默认根；沿用 containment/symlink 目录校验）；在 workdir 运行真实 status/diff；
  `git_diff` 的 path 相对 workdir，越界/不存在 error；默认行为兼容；见 quality §4.44。
  LH-56 `git_diff` 增可选 `stat_only`（只返回 diffstat）；见 quality §4.83。
  LH-63 `git_diff` 增可选 `rev`（commit/branch/tag 比较；安全校验）；见 quality §4.90。
  LH-67 `git_diff` 增可选 `name_only`（只列路径，stat_only 互斥）；见 quality §4.94。
  LH-68 增只读 `git_merge_base`（left/right、共同祖先 full hash、max_items）；见 quality §4.95。
  LH-69 `git_log` 增 `author`/`grep` 可选单行过滤；见 quality §4.96。
  LH-70 `git_log` 增 `since`/`until` 日期过滤；见 quality §4.97。
  LH-71 `git_diff` 增 `ignore_whitespace`（--ignore-all-space）；见 quality §4.98。
  LH-72 `git_show` 增 `name_only`/`ignore_whitespace`；见 quality §4.99。
  LH-73 多模态截图输入（MessageImage/read_image/browser_screenshot 图像结果/
  CLI --image）；见 quality §4.100。
  LH-64 `git_branch_list` 增 `include_remotes`/detached HEAD；见 quality §4.91。
  LH-65 增只读 `git_tag_list`（workdir/max_items；lightweight/annotated）；见 quality §4.92。
  LH-59 增只读 `git_branch_list`（本地分支/current/hash/upstream）；见 quality §4.86。
  LH-51 增只读 `git_log`（workdir/path 过滤、max_items 1..100 默认20，≤16000）；
  见 quality §4.78。
  LH-52 增只读 `git_show`（显式 rev 的 patch/stat；拒绝 option-like rev；
  见 quality §4.79）。
  LH-53 增只读 `git_blame`（行范围/作者/日期/文本，≤16000；真实 git 实测）；
  见 quality §4.80。
  LH-54 `browser_screenshot` full_page 经 CDP 完整页 PNG（640x1600 实测）；
  见 quality §4.81。
- **原子批量编辑**：edit 工具面 `apply_edits`（readOnly=false；readonly 不暴露）；
  edits 1–50 项 path/old_string/new_string/可选 replace_all；所有文件需 fresh
  read_file/hash；先全部预检再逐文件 `_atomicWrite`/read-back、失败逆序回滚、
  `_originals`/restore_file、成功更新 `_observedHashes`；输出≤12000；无新依赖；
  见 quality §4.45。
- **Unified Diff 补丁**：edit 工具面可写 `apply_patch`（readOnly=false；readonly 不暴露）；
  输入 unified diff（git a/b 头、多文件多 hunk、context/-/+、精确 old 行校验/计数）；
  已有目标需 fresh read_file+hash；`_originals`/`_atomicWrite`/read-back/失败逆序
  回滚/成功后更新 hashes；支持 `/dev/null` 新建（目标不存在，restore_file 删除）/
  删除（需 read+hash，restore_file 恢复）、no-newline marker、CRLF（保持 EOL）；
  拒绝 rename/copy、binary、quoted path、fuzzy；输出≤12000；无新依赖；
  见 quality §4.46/§4.47。
- **LSP Hover**：edit 工具面只读 `code_hover`（真实 Dart LSP `textDocument/hover`，
  analyzer idle 后请求；1-based line/column；MarkupContent/MarkedString[] 归一化；
  heading/source sha256/可选 range/hover 内容；null→No hover isError=false；
  输出≤12000；不写文件/不改 `_observedHashes`）；见 quality §4.48。
- **多语言只读 LSP（LH-22）**：`code_symbols` / `code_definition` /
  `code_references` / `code_hover` 按扩展名从可信注册表选择真实 LSP server；
  内置 Dart/Go/C/C++/Rust/Python/TypeScript presets，`SLH_LSP_SERVERS`（仅用户
  进程环境 JSON，≤64KiB，未知字段/重复扩展等 fail-closed）可添加任意语言；
  绝不从工作区文件读 command/args/env，无 shell、无新依赖/常驻 server；每请求
  timeout+清理，initialize capability 门；Dart 才等 `$/analyzerStatus`；
  `code_symbols/definition/references/hover` 已多语言（Dart/Go/C/C++ 实测）；
  LH-23 再把 `code_completion` 与 `code_workspace_symbols`（可选 seed）纳入；
  LH-24 再把 `code_actions` 与 `code_diagnostics`（非 Dart 显式文件）纳入；
  LH-25 再把 `code_format` / `code_rename_preview` / `code_rename_apply`
  纳入（保留 read-before-edit/hash/原子回滚）；LH-26 用真实 pyright/
  typescript-language-server(TS5)/rust-analyzer 验证 Python/TS/Rust presets，修复
  diagnostic URI 规范化、非 Dart client capabilities（publishDiagnostics 等）、
  Rust `experimental/serverStatus` quiescent 等待与 Windows LSP 进程树清理；
  LH-27 让 `SLH_LSP_SERVERS` 支持可信 `settings`（workspace/configuration
  sections）与自定义 `wait_for_server_status`；LH-28 为 workspace symbols 增加
  固定 manifest 自动语言/seed 选择与 selection 行；LH-29 为非 Dart
  `code_diagnostics` 增加目录/工作区有界扫描（单 server、≤20 文件）；见 ADR 0008、
  quality §4.49–§4.56；LH-30 多文件诊断复用单 server 会话（initialize 一次、逐
  文件 didOpen，Dart 仍 analyzer CLI）；LH-31 为 `code_diagnostics` 添加
  all_languages 单调用多 server 分组与共享预算；见 quality §4.57/§4.58。
- 从 README/manifest/现有 CI 发现真实验证命令，不猜、不删失败测试/弱化断言/伪造
  绿色；测试失败/超时/取消/未跑都如实上报并给 artifact/原文路径。
- 先观察后动作自动化：浏览器/PC CUA 先只读/截图/AX 有界；后续输入仅授权 app/
  窗口，显式敏感动作确认、输入间隔、取消/清理、隐私脱敏、外部内容是 untrusted。
- 工具/提示/子代理/记忆/计划等新能力遵循 R1/R2/R3/R6 + 成本/延迟/安全/回滚证据；
  每阶段单独任务卡/ADR；不要因 DSH/Qwen/OpenCode/FAH 有某功能就默认启用。
- 任何代码系统实现若涉及新依赖、协议、存储/权限/平台策略，先 ADR 并获确认；
  Windows bash 安装/检测点、C4 浏览器 vs 桌面优先级等以 roadmap 待确认项为准。

## 6. 提示词、上下文与模型事实

- 任何 prompt/template/section 变更要先回答 R1：新增 token 换来什么具体行为？
  记录验证、成本、rollback；不在业务代码里散落 prompt 字面量。
- 提示资产版本化（`assets/prompts/...`、固定 id/version/hash）、可组合/可审计；
  同会话固定版本/稳定前缀（R3）字节级测试；动态时间/目录/摘要/记忆只能动态区或
  user-role context snapshot；不要悄悄热更新已承诺前缀。
- 工具 guidance 与工具 schema/可用性绑定；不教模型调用不存在的工具；参数/错误
  语义放 schema/工具描述，常驻提示尽量少而精；模型 style 与共享 base 分层，两个
  模型各自 A/B 记录。
- AGENTS/QWEN/CLAUDE 指令是带预算/来源/去重的上下文文件：全局→项目→cwd；超限
  明确省略/截断；变更/移除发通知；用户文件不可覆盖安全/权限边界；不可信内容隔离。
- context 纪律：R2 每请求前预算；压缩/摘要保真保留路径/参数/错误/用户原话/未完成
  义务；工具输出清理截断先于 LLM 摘要；不允许无摘要/丢消息时静默破坏历史（fail-closed）。
  别用 chars/4 冒充精确 tokenizer；未知显示 unknown，不写假零/节省。
- 质量门槛：硬约束零回退；总体 ≤3% 为用户批准门槛（30 条观察允许 0 失败）；新
  strategy/prompt profile 先同任务 A/B，无证据不默认开启；一次运行/无 seed 的
  统计限制照实写。真实 provider usage 与本地估算严格区分。

## 7. UI / UX / 设置规则

- 主题 Iris/Midnight Iris 由语义 token 驱动；不要硬编码单主题色。PC 三栏
  (252/对话/308) >=1200、窄屏单栏底部导航 <1200；360 宽与宽屏都测；不要另做
  中屏/平板专版。
- 所有可见状态来自真实数据：未知=未知，无任务=空态；不做假进度/假工具/假开关/
  假后台。工具/子代理/思考只显示实际事件（不合成隐藏推理）。消息/工具状态行统一
  左图标时间线、紧凑对齐；保留本地 `HH:mm` 时间戳 key `entry-time-*`；DSH 参考
  不照抄文案/任务条。
- 设置界面顶栏 `app-settings-button` 打开对话框：profile 快速选择、endpoint、
  写只读 API key、清除、主题、策略摘要、错误可见；流式生成中禁切。UI 不直接 IO/
  secret/HTTP；状态控制器在 UI，真实实现由 app 通过 `AppSettingsBackend` 注入。
- 主题/策略/profile 等修改必须持久保存且重启恢复；测试 fake backend 与实际
  backend 两条路；不能“改回只内存”。所有配置/未知/故障用的空态文案要诚实。
- Markdown 使用维护中的 flutter_markdown_plus（GFM），代码块保留 highlight_fork
  主题 token/语言标题/CJK；随包 Noto/JetBrains Mono OFL 字体，不引系统字体 hack；
  不新增字体包/UI kit/动画库只因视觉 tweak。
- 动效有限且尊重 disableAnimations；不常驻循环/高频闪烁；无障碍/可读性/触控尺寸。
- 保持平台壳/品牌一致；应用标识/图标/发布渠道尚未定案，不自行上架发布。

## 8. 命令与验证

所有任务从仓库根运行，Flutter package 测试必须 cd 到各自包目录：

```bash
flutter pub get
dart run tool/check_architecture.dart
flutter analyze
dart format --output=none --set-exit-if-changed apps/slh_app/lib apps/slh_app/bin apps/slh_app/test packages tool

(cd packages/slh_domain && dart test)
(cd packages/slh_contracts && dart test)
(cd packages/slh_adapters && dart test)
(cd packages/slh_ui && flutter test)
(cd apps/slh_app && flutter test)
(cd apps/slh_app && flutter build windows)   # 仅在需要/对应步骤时；报告平台/结果
```

最近基线（2026-12-21 LH-127 后）：347 测试（domain 47/contracts 2/adapters 237/UI 36/app 25）、
格式 145 文件、架构 75 文件、Windows Release 成功。不要无解释降测试；如改变基线
解释原因。实际运行结果决定汇报，不把旧数据当当前证据。运行参考仓库脚本/外部
下载不要越界；引用 external URL 记录来源，参考快照 commit/许可证必须带上。

## 9. 工作流、审阅与 Git 授权

1. 读路线/宪法/方法 + `git status`，不动用户未提交工作；明确本轮范围/不做什么。
2. 取直接源码/文档证据 → 最小切片设计（备选/风险/权限/成本 R1/R2）→ 如涉及
   ADR/确认先停下；UI 先定义真实状态/验收。
3. 实现/类型/错误/取消/预算/权限；测试 direct + regressions + firewall；文档同次改。
4. 跑格式/静态/架构/测试/必要构建；真实 UI 看截图；按门槛跑真实质量 A/B；失败
   调查修复，不掩盖。
5. `git diff` 审阅范围/secret/生成物/许可/文档；保留实际证据与限制。
6. 本地 commit（约定式信息）。**夜间授权（用户 2026-12-20）允许验证通过里程碑
   自动本地 commit；push / 创建/移动/删除 tag 必须等用户逐次明确指令，即使此前
   有过推送授权。** 不改已发布历史/不强推；当前未推提交属正常。
7. 汇报结果、验证、未验证/风险、下一步需确认；用户未确认不展开下一阶段。

## 10. 完成定义

- 仅当前确认范围；范围外无改动、无隐藏实现/假数据/依赖。
- 格式/analyze/architecture/相关+全量测试/必要构建通过；真实行为证据（截图/真实
  fixture/模型结果）有保留；未验证平台/能力单列。
- 文档同改（README/路线/架构/配置/UI/质量/ADR/第三方）；链接有效；无 secret/
  endpoint 泄露；依赖许可合法。
- 工作树干净（或明确列出未提交），本地 commit 已做；push/tag 等明确授权；
  不自行开始下一步。遇到需要用户决策/冲突/连续失败：记录、保留可恢复状态、停止。
