# AGENTS.md — Super Light Harness 编码代理手册

> **Windows-first v1 可用版（内部）收尾完成（2026-12-22）**：多工作区/最近列表、
> 纯聊天与工作区独立会话持久化、输入区工作区/权限入口已落地，并完成真实重启/切换
> 验收（LH-293）。三类简单插件均已实现：工作流Skill包；本地stdio MCP工具插件
> （真实Chrome Browser MCP tab list验证）；项目验证检查插件（固定argv+审批）.
> 另新增会话级审批（内存；换会话/重启失效）与新建空工作区目录。最新全量门551测试
> 通过；仍非系统沙箱或对外发布包。[v1 可用版验收](docs/releases/v1.0-usable-acceptance.md)；
> 历史内部RC证据见 [v1 收尾闭路](docs/v1-closure-loop.md) 等。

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
- **当前阶段进展（截至 LH-289）**：C1/C2/C3、C4 只读浏览器/UIA 观察、C5a 工作台最小切片
  （working_set/restore_file/设置持久化）、C5b 历史本地 Qwen 端到端证据、C5c CLI code-mode、
  C5d checkpoint create/list/restore/delete、worktree、多语言 LSP/符号/诊断/格式化/导航、
  coverage_summary、git 只读、多模态读图/截图、C4 受控输入 A（browser_interact）与 B
  （Windows desktop_interact）均已落地。逐项清单/验收/限制见 README、docs/roadmap、
  docs/quality、docs/tasks；历史细节归档见
  [agent-details-lh95-127.md](docs/references/agent-details-lh95-127.md)。
  完整 CUA/跨平台桌面、更多 UIA actions、子代理深化、C6 插件等仍未完成；不得把切片
  完成当完整目标完成。最新自动化基线见本文件第 8 节（以实际运行为准）。
- 阶段顺序（唯一真源 [roadmap.md](docs/roadmap.md)）：
  A 文本 Harness → B 运行时基础 → C0 规划 → C1 只读代码理解 → **C2 受控编辑 +
  统一 bash + 项目验证 → C3 自动化测试/证据 → C4 浏览器/PC 自动化 → C5 长任务/
  工程深化 → C6 可选插件** → D 跨平台发布/长期演进。
- 只做当前已确认阶段；写完代码、测试、文档、验证、审阅后汇报并停。不得“一边等确认
  一边开始下一步”。需求与原则冲突时先说明冲突/代价/备选，不自行换方案。
  **用户 2026-12-21 确认：macOS/Linux 验收暂缓，Windows 版优先做好；其他全部确认推进。**
  即 Windows-first 的更多 UIA actions/桌面截图、原始键鼠/浏览器 profile/登录态/
  下载上传剪贴板、C5 更深长任务/压缩/回放、C6 插件/发布等已授权方向；各新能力仍
  先 ADR/最小切片/权限与边界/测试，不得把确认当已实现；跨平台实测仍暂缓。
- **C4 受控输入（用户已确认 C：AB 都做、全部授权；LH-95/LH-96 均已交付）**：
  [ADR 0010](docs/decisions/0010-c4-controlled-input-proposal.md) 已接受。LH-95 新增
  domain `SlhInputApprovalBroker`、UI 审批 panel、CLI 交互确认、`browser_interact`
  （gate `SLH_CODE_MODE=edit`+`SLH_OBSERVE=1`+`SLH_BROWSER_INTERACT=1`，v11 prompt）；
  每次调用必须用户逐次批准，无 surface/拒绝/取消零动作，隔离临时 headless，
  click/fill/press 有界，文本脱敏，跨域停/超时清理。LH-96 新增 Windows UIA
  `desktop_interact`（gate `SLH_DESKTOP_INTERACT=1`+有效 `SLH_DESKTOP_ALLOWLIST`：
  显式 hwnd+精确唯一 UIA 元素 Invoke/ValuePattern.SetValue/TogglePattern.Toggle/SelectionItemPattern.Select/AddToSelection/RemoveFromSelection/ExpandCollapsePattern.Expand/Collapse，先审批、再重验窗口，
  value 脱敏，COM/20s isolate 清理，password/readOnly/disabled/offscreen/歧义拒绝）；
  不得绕过逐调用审批或把 session 开关当审批。
  LH-150 起 desktopInteract gate开启时 app另提供 `desktop_send_key(hwnd,key)`：
  Enter/Tab/Escape/Backspace/Delete/Left/Right/Up/Down/Home/End/Space/PageUp/PageDown/Insert PostMessageW单键、
  逐调用审批/allowlist/窗口重验、无修饰/文本/坐标/全局hook。
  LH-151/153/157 同gate另有 `desktop_click(hwnd,x,y,button?,double_click?)`：
  left/right/middle一次单击或仅left可选double_click；审批/窗口重验；无光标/全局hook/拖动/文本。
  LH-152 同gate另有 `desktop_type_text(hwnd,text)`：1..200可打印非ASCII控制文本
  逐UTF16 WM_CHAR、逐调用审批/审批与输出脱敏；无剪贴板/IME/修饰/坐标/全局hook。
  LH-154 同desktopRawMouse gate另有 `desktop_drag(hwnd,from_x,from_y,to_x,to_y)`：
  四client坐标0..4095/审批/窗口与客户区重验；PostMessage左键down-held move-up；无全局输入。
  LH-155/159 同desktopRawMouse gate另有 `desktop_scroll(hwnd,x,y,direction
  up|down|left|right)`：垂直WM_MOUSEWHEEL/横向WM_MOUSEHWHEEL一次±120/客户区/
  审批/窗口重验；无光标/全局hook/旧ScrollPattern。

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
- 会话消息/历史经 app 注入的 `ChatSessionStore` 保存在本机 app 数据目录
  （`chat_sessions.json`，按 workspace 分开；store=null 时仍仅内存）；不写
  密钥/图片/provider usage，明文 JSON 与恢复边界见 LH-292/quality。不要再把 UI
  密钥 write-only 做成“读取并显示”。

## 5. Code 系统（C1+）实施时必须遵守的边界

> 至 LH-127（后续新增见 quality/tasks）的逐项实现/数值细节已原样归档到
> [agent-details-lh95-127.md](docs/references/agent-details-lh95-127.md)；本手册保留
> 当前必须遵守的边界。精确验收/限制以 docs/quality、docs/tasks、README 为准。

- **已落地范围（概括）**：C1 只读工厂/指令 loader；C2 edit/write/bash；C3 project_checks/
  run_check/evidence；C4 只读 browser/UIA 观察 + 受控输入 A（浏览器）与 B（Windows UIA）；
  C5a working_set/restore_file/设置持久化、C5b 历史本地 Qwen 端到端证据、C5c CLI
  code-mode、C5d checkpoint create/list/restore/delete；worktree、多语言 LSP、coverage
  解析、git 只读、多模态图像输入/截图等。**完整 CUA/跨平台、更多桌面 actions、子代理
  深化、未授权插件/C6 仍未实现。** 只做已确认阶段；不得把 session gate 当逐调用审批，
  不得宣称系统级沙箱；未实测平台不背书。
- **工具契约**：name/description/typed schema/输出/错误/超时/cancel/permission/budget；
  不可用/无权限/无平台能力不注入；关闭能力零 prompt/零工具/零调用/零后台/假数据。
  新工具/提示/子代理/记忆等须 R1/R2/R3/R6 成本证据、默认关闭，涉及新依赖/权限/协议/
  存储/平台策略先 ADR 与用户确认；不弱化架构 firewall。
- **文件/shell**：edit 必须 read-before-edit + sha256 陈旧检测 + canonical/symlink 越界
  防护 + exact/最小 patch + 原子写/read-back/失败回滚 + restore_file；Windows 必须
  MSYS2/Git Bash 前置检查，禁止回退 cmd/PowerShell/WSL、不读用户 rc；三平台统一 bash
  语义，adapter 管 cwd/timeout/cancel/进程树/退出码/输出限制/spill/环境清洗；Windows
  超时转为当前 workspace 内存后台 job（bash_job list/status/wait/kill），用 Win32 Job
  Object 清理树，无自动 TTL/跨进程持久化后台。
- **代码智能/LSP**：Dart 诊断默认真实 analyzer CLI，非 Dart 走可信注册表（内置或进程环境
  `SLH_LSP_SERVERS`），绝不从 workspace 读 command/env；capability 声明门、畸形/
  歧义/缺失 fail-closed；只读导航（symbols/definition/references/hover/implementation/
  typeDefinition/signatureHelp/callHierarchy/typeHierarchy/highlights/selectionRange/
  foldingRange/inlayHints/documentLinks/codeLenses/completion/codeActions/format 预览等）
  不写文件、不改 observed hash、输出/项数/时间有界；LH-210 增加 built-in dockerfile preset
  （docker-langserver --stdio，SLH_DOCKERFILE_LANGUAGE_SERVER_PATH，extensions .dockerfile，
  exact lowercase basenames Dockerfile/Containerfile），`LanguageServerSpec.supportsPath`/
  `languageIdForPath` 统一文件名+扩展选择并用于 diagnostics 过滤与 didOpen languageId；
  LH-211 custom JSON 新增可选 `file_names`（1..32精确 basename，小写全局去重，仅
  [a-z0-9_+.-]无路径分隔符；extensions 或 file_names 至少一个非空；language_id
  映射两类，language_ids key 必须列于其一且全覆盖），custom 也使用同一 supportsPath/
  languageIdForPath 路径；LH-213 增 built-in prisma preset（`.prisma`，
  prisma-language-server --stdio，SLH_PRISMA_LANGUAGE_SERVER_PATH；临时真实
  31.13.0 验证 symbols/零诊断/坏 schema 3 条错误）；`sql-language-server@1.7.1`
  在 Node24 启动 ERR_PACKAGE_PATH_NOT_EXPORTED，未接入；LH-214 增 built-in svelte
  preset（`.svelte`→svelte，svelteserver --stdio，SLH_SVELTE_LANGUAGE_SERVER_PATH；
  临时真实 0.19.2 验证 symbols/真实 legacy/on:click 警告与坏组件 js_parse_error）；
  LH-215 调查 @vue/language-server@3.4.4（符号/诊断/坏组件均30s timeout）与
  graphql-language-service-cli@5.0.0（stream启动成功但 SDL/query 均0 symbols、坏query
  无诊断），均不满足统一契约未加入内置（无代码/测试改动，只文档调查）；
  LH-217 增 built-in vim preset（`.vim`→vim，vim-language-server --stdio，
  SLH_VIM_LANGUAGE_SERVER_PATH；临时真实 2.3.1 验证合法零诊断/坏语法真实诊断；
  documentSymbol 实际返回0，测试只断言 outline 头/源 hash 不宣称符号）；XML
  @xml-tools/language-server 无 bin、solidity-language-server 无 symbols 且坏源码
  零诊断，未接入；不自动安装/执行 Docker；LH-230 增 built-in toml preset
  （`.toml`→toml，taplo lsp --no-auto-config stdio，SLH_TOML_LANGUAGE_SERVER_PATH；
  临时真实 0.10.0 验证 7 symbols/合法0诊断/坏 TOML ERROR expected "]"）；LH-233 验证既有 Bash preset 依赖 shellcheck 0.12.0（合法0诊断/坏脚本 SC1073/SC1010/SC1050/SC1072），installHint 补 shellcheck 并加强原测试；LH-234 Bash/Shell 诊断在缺 shellcheck 时由可信 registry 标记可操作原因并 fail-closed（不再 false-clean），依赖存在不阻断。
  写操作（rename_apply/format apply）
  保留 read/hash/atomic/rollback/restore；LSP WorkspaceEdit resource operations 在任意
  写入前整体拒绝；每请求 timeout/清理、不常驻全仓索引。
- **诊断/检查/覆盖率**：诊断解析 severity/code/source/range/计数且有界；run_check 复用
  bash/超时/attempts≤2/每 attempt 日志/evidence/可选 test_summary（best-effort、unknown
  不伪造）；test_filter 仅可信注册检查与模板；project_checks 的任意语言注册表只读进程
  环境 `SLH_PROJECT_CHECKS`（workspace 只能存在 manifest marker、不能注入命令）；
  coverage_summary 只解析已有 LCOV/Go/Python/Istanbul/Cobertura/JaCoCo/Clover XML 报告（≤8MiB、≤5000
  文件、输出≤12000），不运行测试/覆盖率工具、不打开报告引用源路径、外部路径脱敏。
  LH-219 JaCoCo XML：只读标准 DOCTYPE 声明（不解析 DTD），按 sourcefile line
  的 ci/mi/cb/mb 得行/分支计数与最差覆盖排序；不读取 class/method 聚合计数。
  LH-225 真实 JaCoCo 0.8.13（Zulu Java25 agent+CLI）XML fixture 回归：真实
  报告 lines7/9、branches3/4、uncovered_lines=3,11 与 aggregator counters 一致；
  临时 jar/exec/HTML 已清理，不入依赖；仅 sessioninfo 脱敏。
  LH-221 coverage XML 按真实根元素路由（skip BOM/prolog/注释/DOCTYPE），
  不被注释里的 `<report` 误导；旧解析器/边界不变。
  LH-222 Clover XML：Cobertura 失败后的只读 fallback；按 stmt line num/count
  计行覆盖，file-level metrics conditionals/coveredconditionals 计分支；
  method/cond 不充作语句行，不读源/不执行工具；tool schema 已同步。
  LH-224 only-test：JaCoCo/Clover 加入 UTF-8 BOM 全格式回归；两格式3文件
  max_files=2 最差排序/Truncated 说明/Summary 2 shown of3/输出≤12000/bytes不变。
  LH-218 `run_check` 可选 `junit_xml_path`（workspace-relative、最终 attempt 后读取
  ≤1MiB UTF-8 JUnit XML，reject DOCTYPE/ENTITY；按 testcase 得 junit-xml
  failed/passed/skipped 与失败名，success source=junit_xml；缺失/畸形写
  junit_xml_error 而不伪造，不自动生成报告/执行内容）。LH-223 边界回归：越界
  ../outside.xml/1MiB+1/畸形均 unavailable（不泄露外部 secret/不伪造摘要），
  UTF-8 BOM 有效报告正常识别；仅 test 变更。LH-243 真实 pytest 9.1.1 JUnit
  fixture（pass/fail/skip，已脱敏易变字段）经 run_check 得 failed1/passed1/
  skipped1 与 test_sample::test_fails；新1 real-pytest test。
- **Git/worktree/checkpoint**：只读 git_status/diff/log/show/blame/branch_list/tag_list/
  merge_base；固定参数、无 shell、rev/path 验证；worktree 固定 `.slh-worktrees/<slug>`
  + 新分支 `slh/<slug>`，remove 无 --force、保留 branch，绝不自动 merge/commit/push；
  checkpoint 显式 create/list/restore/delete，仅针对本工作区快照文件/目录，不触碰
  workspace/git，无自动 GC/通配批量；外部改动/越界拒绝；restore_file 仅当前连接内存。
- **working_set/上下文**：仅 `SLH_WORKING_SET_CONTEXT=1` 时附加有界动态区，stablePrefix
  逐字节不变；notes untrusted/may stale，空/坏返回 ''、截断有提示；新 strategy/prompt
  默认关，先同任务 A/B；不得假称精确 tokenizer/节省；未知平台/模型不替代验证。
- **工具图像/截图展示**：工具返回的图像经模型消息独立传递；host-only 图像只经
  `ToolOutput.structured`→`ModelToolCallFinished.images`→`ChatToolCall.images`
  在展开工具结果中显示（校验后 ≤4 张、内存、不写盘/不重发模型）；畸形 host
  metadata 忽略不影响模型流。 LH-133 回归证明后续出站 prompt 无工具图像/无 tool-role 消息。
- **Windows 窗口截图（LH-144）**：只读 `desktop_screenshot(hwnd)`，显式可见非最小化
  top-level hwnd；GDI PrintWindow/BitBlt→内存RGBA→PNG；≤4096px/≤16M像素/≤16MiB，
  system temp唯一artifact+MessageImage+sha；无输入/焦点/激活/workspace写；pixels
  untrusted；其它平台仅错误；尚未验证真实第三方/硬件加速/受保护窗口/高DPI。
- **观察/截图/文本边界**：临时 artifact 仅系统 temp 且唯一命名，不写 workspace；URL
  schema maxLength2048/拒绝 ASCII 控制字符，观察工具启动前校验；截图 PNG signature/
  IHDR chunk（length13/完整≥33 bytes/CRC32）/≤16MiB/每轴≤16384px（4条路径统一）；browser_interact screenshot 仅 opt-in 审批后、只 click/press
  无 fill、有界临时 artifact+MessageImage，失败/超时清本次 artifact，成功保留；输出
  截断不得拆分 UTF-16 surrogate pair；其他 artifact 命名/审批显示字段有界。
- **C4 受控输入（用户确认 C/AB 已授权，ADR 0010；LH-95/96 起）**：browser_interact
  仅 edit+observe+`SLH_BROWSER_INTERACT=1`；http(s) URL + 1..8 click/fill/press
  （Enter/Tab/Escape）；LH-163…176另加 double_click/right_click/hover/drag、scroll四方向、press导航/分页键、fill空清除，仍审批/同源/敏感拒绝；
  隔离临时 headless，同 origin 校验、跨域停止、敏感字段/支付/上传下载/剪贴板拒绝、
  fill 原文脱敏、timeout/清理；无浏览器 executable 审批前失败；不连用户 profile、
  无原始坐标键鼠/任意 JS。desktop_interact 仅 Windows `SLH_DESKTOP_INTERACT=1` +
  有效 `SLH_DESKTOP_ALLOWLIST`；显式 hwnd+精确唯一 UIA selector，先审批再重验身份；
  仅 Invoke/ValuePattern.SetValue/TogglePattern.Toggle/SelectionItemPattern.Select/AddToSelection/RemoveFromSelection/ExpandCollapsePattern.Expand/Collapse，password/readOnly/disabled/offscreen/场景最小化/
  歧义/预算截断 fail-closed；COM 清理/20s、value 脱敏；不恢复/激活窗口。
- **C6只读manifest审计（LH-187，ADR0012仍Proposed）**：`capability_manifest_audit(path)`
  只在 `createCodingWorkspaceTools(... capabilityManifestRead:true)` 注入；app/CLI
  要求 edit+observe+显式 `SLH_CAPABILITY_MANIFEST_READ`，默认/只读工具集均无；只读
  单文件≤64KiB严格UTF8+JSON schema/重复键校验，输出摘要/sha不回显raw片段内容，
  不安装/启用/执行/写文件；不是完整插件宿主。LH-253 同门控新增只读
  capability_manifest_catalog：显式 paths 1..8 个manifest，canonical containment/
  每份≤64KiB/严格decoder/重复拒绝、排序摘要+sha256、无raw/无install/enable/execute；
  ADR0012仍Proposed，仅追加注记。LH-257（用户接受ADR0014首切片）同门控新增
  capability_manifest_stage/staged：仅当前_Workspace内存暂存已校验声明（≤8、
  重复id拒绝、新实例清空），enabled=false/injected=false/persist=false；
  无写盘/持久安装/执行/注入。
  LH-258–260 `CapabilityManifestInstallStore`（ADR0014第二片，受信库primitive）：
  显式root下install/list/uninstall/upgrade禁用声明副本；sha256(id).json、
  canonical路径/≤64KiB strict decoder、≤32份、唯一temp原子rename、备份读回
  回滚、损坏/篡改fail-closed；尚无app/模型工具/真实执行。LH-261–263 `slh_capabilities`
  CLI显式--store执行list/install/upgrade/uninstall，退出码0/64/65/66，全部命令
  --json统一schema slh.capabilities.v1，仅元数据无raw。LH-264–265 只读UI声明查看器
  （app loader→settings dialog显式store路径，元数据/enabled=false/executed=false，
  无IO UI/写操作）。LH-266 纯domain `CapabilityActivationGate`/不可伪造lease：
  经既有 SlhInputApprovalBroker 单次请求批准后创建内存session租约；无surface/
  denied/cancel/disposed/非session scope fail-closed；revoke/dispose失效；
  仅状态无执行/注入/宿主 wiring。LH-267–268 trace `--kind`/UI FilterChip筛选
  仅时间线显示，摘要仍全加载记录。
- **C5 R4 输出截断（LH-202）**：`HarnessModelGateway` 将 `toolOutputPolicyProvider`
  同时传入普通 `_SlhHarnessToolAdapter`；policy enabled 时在真实 code tool 返回后
  用 `ToolOutputTruncator` 清洗/头尾截断文本（≤maxCharacters、保留头尾与截断标记），
  同一文本进入下一轮模型请求与 `ModelToolCallFinished.output`，图片/structured/isError
  保持不变；disabled/null 逐字不变，仍 call-time 读取。CLI 增显式
  `SLH_TOOL_TRUNC=1`+`SLH_TOOL_MAX_CHARS=256..24000`（默认8000，非法创建 gateway
  前退出64）；默认 CLI 无 provider。UI 既有默认策略因此终于覆盖代码工具；无新依赖/
  prompt/schema。
- **C5 CLI profile（LH-206/207）**：`slh_chat.dart` 仅在显式 `SLH_PROFILE` 时加载
  model_profiles/prompt 资产（`SLH_MODEL_PROFILES` 或 prompt 资产旁默认），按 profile
  解析 gateway/model/baseUrlEnv/credentialEnv/contextWindow/maxOutputTokens/
  thinkingEnabled/reasoningEffort/allowPrivateHttp/subagentsEnabled/promptProfile/
  strategyDefaults；未知 profile、缺失 endpointEnv/prompt 资产 fail-closed 退出64，
  不静默公网/legacy prompt。显式 CLI flag 覆盖 provider/model/base-url/context/
  maxOutput/thinking/reasoning；key 优先级 `--api-key-env` > SLH_API_KEY > profile
  credentialEnv > provider env；无 profile 时 legacy 行为不变。CLI 不读 UI settings/
  DPAPI；无 `--no-*` flag。LH-216 增 `--profile <id>`（`cliEffectiveProfileId`：
  显式 flag trim 后非空优先于 SLH_PROFILE；空 flag 受控 FormatException，未知 id
  `profile 配置错误: Model profile "<id>" is not registered.` 退64）；真实 loopback
  验证 flag 双向切换模型、无 flag env 回退、未知/空值不请求。LH-207 以
  `cliEffectiveSwitch`/
  `cliEffectiveReasoningEffort` 实现显式 flag > 显式 env > profile 默认：
  `SLH_THINKING`/`SLH_SUBAGENTS`/`SLH_ALLOW_PRIVATE_HTTP` 可 env=0 关闭 profile
  默认，`SLH_REASONING_EFFORT` 按 app 的 max/xhigh→xhigh、off/none→none 归一；
  真实请求体验证 thinking/env0/flag/max。LH-209 补 CLI
  `SLH_CONTEXT_WINDOW`/`SLH_MAX_OUTPUT_TOKENS`（flag > env > profile > 旧默认；
  非整数/低于最小值在 gateway 前 `预算配置错误` 退64）与 `SLH_SYSTEM_PROMPT`
  （flag > env > profile prompt > 默认；同时作为 code mode 的 systemOverride）。
  真实 loopback 验证 env/flag max_output_tokens 与 instructions sentinel；profile
  prompt 判别性证据以自定义 stableInstructions sentinel 确认（cloud_strong 与默认同文
  不能用长度证明）。LH-212 补 CLI `SLH_PROVIDER` 统一 helper：flag > 非空 env >
  profile.gateway > openai；支持 app 同款 openai-responses/openai_responses/
  anthropic-messages 别名；非法 env 在预算/gateway 前 `provider 配置错误` 退64。
  真实 loopback 验证 env 切 Anthropic /v1/messages、flag 覆盖回 OpenAI
  /v1/responses、非法 env 不请求。真实 loopback 验证 profile model/prompt/thinking
  请求字段与未知/缺 endpoint 早拒绝。
- **LH-226 `--list-profiles`**：在 help 后/选择/预算/gateway 前短路：读取既有
  prompt/model profile 资产，按 id 输出 id/displayName/gateway/model/prompt/
  images（单行/限长，不含 endpoint/credential 环境变量名/密钥），无模型请求/
  API key；渲染 helper 在 cli_profile_assets.dart；坏资产 `profile 配置错误`
  退64。LH-231 `--list-profiles --json` 输出固定 schema slh.cli.model_profiles.v1
  （profiles 按id，id/display_name/gateway/model/prompt_profile/images）单行JSON；
  单独 --json 报64，沿用相同公开字段/省略规则。LH-241 增 `--model-profiles <path>`
  （flag > SLH_MODEL_PROFILES > prompt资产旁；显式空/缺失fail-closed），
  list-profiles 与正常profile选择共用。LH-246 以真实 loopback HttpServer
  验证显式 --model-profiles 的临时 profile.model sentinel 被 /v1/responses 请求接收，
  输出 mock 文本且 fake key 不泄露（新增1 test）。
- **LH-228 `--version`**：新 cli_version.dart `slhCliVersion`（测试校验与 pubspec
  version 一致）；slh_chat/slh_trace 打印各自名称+版本并退出0，在资产/密钥/
  网络读取前短路；不写文件/不联网，3 app tests。
- **LH-229 `slh_trace --json`**：domain TraceReplaySummary.toJson/新
  renderTraceMetadataSummaryJson；固定 schema slh.trace.metadata_summary.v1、
  scope loaded_records；仅 counts/tokens按source/compression聚合，无timeline/
  原始记录；CLI flag可路径前/后，与summary-only同用JSON优先；校验/退出码不变。
- **LH-227 `slh_trace --summary-only`**：纯 domain renderTraceMetadataReplay
  加可选 summaryOnly=false；true 仍校验全部记录并输出同一 counts/tokens/
  compression 摘要，以 timeline_omitted 替代时间线；CLI 允许 flag 在路径前/后，
  恰好一路径/坏 trace 65/缺失66，正常摘要无 timeline/不写文件。
- **C5 CLI 预算（LH-204）**：`cliBudget` 将 `Budget` 的 ArgumentError 转为受控
  FormatException；`slh_chat.dart` 在 `--help` 后、图片/workspace/trace/gateway 前
  校验，错误输出 `预算配置错误` 并退出64；合法预算语义不变，无新依赖/prompt/tool。
  真实验证非法 `--context-window 100 --max-output-tokens 100` 不创建 trace 文件、
  不出现 Unhandled exception、stdout空；回归见 `cli_context_compactor_test.dart`。
- **C5 CLI 摘要（LH-201）**：`slh_chat.dart` 仅显式 `SLH_SUMMARY=1` + 代码模式
  （workspace/prompt 资产）时经真实 `ContextManager` 做滚动摘要；默认关闭。
  `SLH_SUMMARY_THRESHOLD`（有限数 (0,1]，默认1.0）/`SLH_SUMMARY_KEEP`（1..1000，
  默认6）校验不合即创建 gateway 前退出64；prompt 资产 summaryInstructions 复用，
  不新增提示字面量。`CliContextCompactor` 只采用 wasCompressed 结果、上轮 usage
  只消费一次并在失败/取消后清零，完成时才写回压缩后的 `_history` + assistant；
  实际压缩 stderr 显示消息数与本地估算，摘要异常 fail-closed。默认无 manager/无额外
  调用；无 CLI A/B/跨平台证据，不宣称已默认开启；摘要请求不经过 trace recorder。
- **C5 trace（LH-188–200、205，ADR0013仍Proposed）**：显式 `TraceMetadataRecorder`
  只旁路有界元数据、droppedRecords计数，不存raw delta/tool结果/error message；
  chat_bootstrap仅 `SLH_TRACE_CAPTURE=1`+显式非空 `SLH_TRACE_EXPORT_PATH` 新路径
  才wrap，默认无包装/无文件，dispose关原gateway后Windows-first writer导出，
  失败传播不吞。LH-205 增加 `recordingContextManager`，只在实际
  `wasCompressed=true` 时写 `compressionDecision`（before/after localEstimate、
  retained=result.messages.length、dropped=max(0, history.length-result.length)，
  不存摘要/原文/usage；异常透传/无压缩不记），UI bootstrap 与 CLI summary 的
  opt-in trace 都在构造真实 manager 后包装；summary 调用自身 token仍不入trace。
  LH-196 recorder保留≤2000记录/编码≤1MiB，超限不增index计dropped，
  不影响主模型流；LH-197用真实loopback Responses SSE→显式capture→文件导出验证
  metadata-only；LH-198新增纯domain摘要/受控明文时间线渲染与独立只读
  `bin/slh_trace.dart <file>`（经显式reader，无模型/网络/工具/写入，坏输入不回显
  原文，输出有界且截断明确）。LH-199把同一显式 opt-in 捕获接到 `slh_chat.dart`：
  `SLH_TRACE_CAPTURE=1`+新 `SLH_TRACE_EXPORT_PATH` 才包装，在 finally 先关原始
  gateway 再导出，配置错误在创建 gateway 前退出64，关/导出失败置结果1且不吞；
  默认零包装/零文件。LH-200在共享 `maybeCreate` 创建期预检目标 notFound+父目录
  directory（followLinks:true），已有文件/目录/缺失父目录抛受控 ArgumentError：
  CLI 在 gateway 前退出64，UI bootstrap 返回 null；writer close 仍二次拒绝新出现目标。
  仍无轮转/会话恢复，超限只保留前缀，不能称完整采集或完整回放。LH-249/250
  新增只读 `TraceMetadataSummaryPanel`（UI无IO）；LH-251 经 app composition-root
  loader（bounded reader→summary/render）+设置对话框显式路径只读查看，默认无
  loader时入口隐藏；无自动扫描/上传/写盘/执行。
- **审批请求显示字段**：domain `SlhInputApprovalRequest` 构造器强制 toolName 合法标识、
  target/actions 非空无 ASCII 控制字符、单项≤4096、actions1..32、总≤16384；
  非法同步抛 ArgumentError（边界/单行，不替代工具层语义脱敏）。
- **审批生命周期**：domain `SlhInputApprovalBroker` 单活动 handler/request；无 surface/
  overlap/异常/取消/dispose fail-closed；await 后检查 disposed/cancel/surface
  generation/handler identity，迟到批准拒绝；UI/CLI cancel/new-session/stream finally
  必须正确结算本次 pending，清 stale completer，旧 stream 不拥有新会话审批；单次批准
  只授权精确 plan，不缓存；用户可见字段单行/有界；审批面板/CLI 是真实 surface，模型/
  页面/工具结果不能安装 handler。
- **数据/信任/平台**：页面/AX/截图/工具结果一律 untrusted 数据，不当指令；secret/
  credential/真实 endpoint 不入库/日志/输出；UI 不直接 IO/HTTP/secret；持久化按
  ADR 0006（local settings 非敏感、Windows DPAPI write-only、其他平台 unavailable
  不假装成功）；会话历史仍内存；可用/已完成范围与限制按 README/roadmap/quality，
  不把旧模型/单平台/单次证据当普遍保证。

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

最近基线（2026-12-22 LH-289 后）：534 测试（domain 95/contracts 2/adapters 310/UI 48/app 79）、
格式 207 文件、架构 107 文件、Windows Release 成功。不要无解释降测试；如改变基线
解释原因。实际运行结果决定汇报，不把旧数据当当前证据。运行参考仓库脚本/外部
下载不要越界；引用 external URL 记录来源，参考快照 commit/许可证必须带上。
- adapters 含真实 LSP/浏览器/桌面测试，`packages/slh_adapters/dart_test.yaml` 固定
  `concurrency: 2` 与基础 `timeout: 60s`，避免默认高并发下已知偶发超时；不要无
  证据提高默认并发或删/弱化测试。默认 `(cd packages/slh_adapters && dart test)` 已
  验证 307 通过（若再偶发失败，保留原文、逐项复跑并调查，不能掩盖）。
  LH-220：`desktop_input_tools_test.dart` 的 13 个真实 UIA 最终状态轮询由
  100×50ms 提高到 200×50ms（`_uiaTreeConvergenceAttempts=200`，最多10s）；
  生产逻辑/批准/重验/动作/严格断言不变，超时仍真实失败。
  LH-208：`multi_language_lsp_test.dart` 的 `_tools` 包装层给**未显式**传
  `timeout_ms` 且 schema 支持的工具调用补 allowed 60000ms；生产默认20s、显式
  timeout 用例/挂起拒绝用例不变，仅为真实 gopls 冷启动留余量，不隐藏真实超时。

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
