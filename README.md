# Super Light Harness（SLH）

> **Windows-first v1 可用版（内部）收尾完成（2026-12-22）**：
> 已补多工作区/最近列表、纯聊天与工作区独立会话持久化、输入区权限/工作区入口；
> 重启恢复和切换已真实验证（LH-293）。用户要求把三类简单插件纳入1.0：
> 工作流Skill包、本地 stdio MCP 工具插件（真实 Chrome Browser MCP `tab list`
> 验证）、项目验证检查插件均已交付；输入区工作区/权限入口、新建文件夹并打开、
> 会话级审批（仅 MCP/验证工具，内存、换会话/重启失效）已补；图片上限10张。
> 最新全量门551测试通过、Windows Release成功。
> 历史内部 RC 验收仍见 [v1 收尾闭路](docs/v1-closure-loop.md)/[验收记录](docs/releases/v1.0-rc-acceptance.md)；
> 不是对外发布包或完整产品；尚未 push/tag。

一个本地优先、多模型、透明的 **AI Harness / 编程开发系统**。推理交给现有模型与
engine，SLH 负责上下文、提示资产、工具、安全边界、可观测性与精致 UI；首要总宗旨是
**效率、效能、快速、节省**，正确性/安全/诚实是硬底线。

> **当前阶段：C1/C2/C3、C4 只读观察（DOM/窗口枚举/UIA AX 树/浏览器错误诊断/无障碍树/只读截图）、C5a 工作台、C5b 真实 Qwen、C5c CLI code-mode、C5d 持久化 checkpoint、LH-2.1 working_set 动态上下文（opt-in）、LH-2.2 checkpoint_delete、LH-3 bash 超时进程树收尾、LH-4 去 PowerShell（Dart FFI Job Object）、LH-5 清空剩余 PowerShell 调用（Dart FFI 窗口/UIA）、LH-6 超时转后台 handoff（bash_job）、LH-7 Dart 真实诊断与文件版本（code_diagnostics）、LH-8 Dart LSP 符号大纲（code_symbols）、LH-9 Dart LSP 定义/引用导航（code_definition / code_references）、LH-10 Dart LSP 补全与重命名预览（code_completion / code_rename_preview）、LH-11 受控应用 Dart LSP 重命名（code_rename_apply）、LH-12 Dart LSP 工作区符号搜索（code_workspace_symbols）、LH-13 Dart LSP 格式化（code_format）、LH-14 Dart LSP Code Actions 只读预览（code_actions）、LH-15 工作区隔离 Git Worktree（worktree_list/create/remove）、LH-16 worktree 内项目检查（project_checks/run_check workdir）、LH-17 worktree 内 Git 状态与差异（git_status/git_diff workdir）、LH-18 原子批量精确编辑（apply_edits）、LH-19 Unified Diff 补丁应用（apply_patch）、LH-20 apply_patch 兼容性增强（no-newline/CRLF/新建/删除）、LH-21 Dart LSP Hover 悬停信息（code_hover）、LH-22 多语言只读 LSP 导航、LH-23 多语言补全与工作区符号、LH-24 多语言诊断与 Code Actions、LH-25 多语言格式化与受控重命名、LH-26 真实多语言 server 验证与协议兼容加固、LH-27 任意语言 LSP 的 settings 与 readiness 配置、LH-28 工作区符号自动语言选择、LH-29 非 Dart 诊断的目录/工作区扫描、LH-30 单 server 会话批量诊断、LH-31 单调用多 server 诊断分组、LH-32 run_check 结构化测试失败摘要、LH-33 Node/JS 测试器结构化摘要、LH-34 run_check 目标测试筛选、LH-35 更多项目检查生态发现（.NET/Maven/Gradle）、LH-36 dotnet test 结构化摘要、LH-37 .NET/Maven/Gradle test_filter、LH-38 Node/Jest/Vitest test_filter、LH-39 run_check 每次 attempt 证据保留、LH-40 Maven/Gradle 真实验证、LH-41 Maven/Gradle 结构化测试摘要、LH-42 CMake/CTest 发现与 test_filter、LH-43 CTest 结构化测试摘要、LH-44 code_implementation 实现定位、LH-45 code_type_definition 类型定义、LH-46 code_signature_help 签名帮助、LH-47 只读 browser_screenshot、LH-48 code_call_hierarchy 调用层级、LH-49 code_document_highlights 局部符号高亮、LH-50 跨 server LSP 真实验证、LH-51 只读 git_log、LH-52 只读 git_show、LH-53 只读 git_blame、LH-54 browser_screenshot full_page、LH-55 code_call_hierarchy max_depth、LH-56 git_diff stat_only、LH-57 code_type_hierarchy 类型层级、LH-58 browser_screenshot selector、LH-59 只读 git_branch_list、LH-60 selector 非法 CSS 诊断、LH-61 code_selection_range 语法选择范围、LH-62 code_folding_range 代码折叠范围、LH-63 git_diff rev 比较、LH-64 git_branch_list remotes/detached HEAD、LH-65 只读 git_tag_list、LH-66 code_inlay_hints 内联提示、LH-67 git_diff name_only、LH-68 只读 git_merge_base、LH-69 git_log author/grep 过滤、LH-70 git_log since/until 日期过滤、LH-71 git_diff ignore_whitespace、LH-72 git_show name_only/ignore_whitespace、LH-73 多模态截图输入（本地 Qwen 视觉实测）、LH-74 多模态 UI/能力补齐、LH-75 任意语言可信项目检查注册表（SLH_PROJECT_CHECKS）、LH-76 只读 LSP 文档链接与代码透镜（code_document_links / code_lenses）、LH-77 LSP WorkspaceEdit resource operations 写前拒绝、LH-78 自定义检查安全测试筛选模板（test_filter_template）、LH-79 可信 LSP server 的 manifest_files 自动选择、LH-80 code_actions 只读 codeAction/resolve、LH-81 code_document_links 只读 documentLink/resolve、LH-83 code_completion 只读 completionItem/resolve、LH-84 只读 LCOV coverage_summary、LH-85 coverage_summary 支持 Go coverprofile、LH-86 coverage_summary 支持 Python coverage.py JSON、LH-87 coverage_summary 支持 Istanbul coverage-final.json、LH-88 coverage_summary UTF-8 BOM 修复、LH-89 code_workspace_symbols opt-in all_languages、LH-90 run_check flaky retry evidence、LH-91 all_languages 真实 Dart+Go 验证、LH-92 coverage_summary 报告上限 8 MiB、LH-93 coverage_summary 支持 Cobertura XML、LH-94 Cobertura XML 边界/BOM 回归测试、LH-95 逐调用审批 seam + browser_interact（切片 A）、LH-96 desktop_interact（Windows UIA 切片 B）、LH-97 browser_interact 验收边界测试、LH-98 desktop_interact 敏感/只读/禁用控件真实测试、LH-99 UIA 节点预算真实有界修复、LH-100 browser_interact 最终输出填值脱敏、LH-101 同源查询编码脱敏真实 E2E、LH-102 desktop_interact 最小化窗口显式拒绝、LH-103 bash 临时脚本并发碰撞修复、LH-104 desktop_interact 批准后最小化竞态真实测试、LH-105 bash 大输出 spill 文件并发碰撞修复、LH-106 run_check evidence 文件名并发防碰撞加固、LH-107 checkpoint id 并发碰撞加固、LH-108 performWin32UiaAction 平台边界最小化保护、LH-109 desktop_interact 批准后窗口标题变化真实测试、LH-110 审批等待中 dispose/cancel 后迟到批准拒绝、LH-111 UI 新会话清理 pending approval、LH-112 审批 handler 清除/替换后迟到批准拒绝、LH-113 新会话 pending approval 无 cancel-token 回归、LH-114 审批结算清理/旧 stream 所有权、LH-115 真实 offscreen UIA 目标审批前拒绝、LH-116 browser_interact URL 长度/控制字符审批边界、LH-117 只读浏览器观察工具 URL 边界一致化、LH-118 desktop_interact 审批显示字段有界化、LH-119 browser_interact 可选审批后截图、LH-120 浏览器观察截断 UTF-16 代理对安全、LH-121 工作区只读工具截断 UTF-16 代理对安全、LH-122 剩余截断路径 UTF-16 代理对安全、LH-123 截断审计收尾（Windows 标题/质量报告 answer）、LH-124 只读浏览器截图 artifact 文件名并发唯一化、LH-125 browser_interact 截图失败/超时临时 artifact 清理、LH-126 截图失败清理 tracker 可测化/确定性测试、LH-127 browser_interact 审批前浏览器可用性预检、LH-128 真实审批截图到下一模型轮 ImageBlock 的 gateway 集成测试、LH-129 domain 审批请求显示字段统一有界/单行校验、LH-130 desktop_interact selector 拒绝全部 ASCII 控制字符、LH-131 browser_interact selector 拒绝全部 ASCII 控制字符、LH-132 工具返回截图在 UI 展开工具结果中展示、LH-133 host-only 工具截图不进入后续出站提示历史的回归测试、LH-134 gateway 解析 host-only 工具图像避免重复整图复制、LH-135 浏览器只读/受控截图统一正尺寸与≤16384px 边界、LH-136 截图校验完整 PNG signature/IHDR chunk header、LH-137 浏览器截图校验 IHDR chunk CRC32、LH-138 只读 browser_screenshot selector 统一拒绝全部 ASCII 控制字符、LH-139 Windows desktop_interact 新增审批后 UIA TogglePattern.Toggle、LH-140 Windows desktop_interact 新增审批后 SelectionItemPattern.Select、LH-141 并行负载下时序敏感测试稳定化、LH-142 Windows desktop_interact 新增 ExpandCollapsePattern Expand/Collapse、LH-143 Windows desktop_interact 新增多选 AddToSelection/RemoveFromSelection、LH-144 Windows 只读 desktop_screenshot 真实窗口截图、LH-145 desktop_screenshot 真实窗口像素内容解码回归、LH-146 desktop_screenshot 最小化/失效 hwnd 拒绝与无 artifact 残留测试、LH-147 desktop_screenshot 有符号 RECT 支持负位置窗口、LH-149 desktop_screenshot 四并发 artifact 唯一性回归、LH-150 Windows desktop_send_key 审批后 Enter/Tab/Escape 单键输入、LH-151 Windows desktop_click 审批后客户端左键点击、LH-152 Windows desktop_type_text 审批后 WM_CHAR 有界脱敏文本输入、LH-153 desktop_click 支持 left/right/middle 单次点击、LH-154 Windows desktop_drag 审批后客户端左键拖动、LH-155 Windows desktop_scroll 审批后单格 up/down 滚轮消息、LH-156 desktop_send_key 扩展有界编辑/导航键、LH-157 desktop_click 可选 left double_click、LH-158 CLI raw desktop工具gate零暴露回归、LH-159 desktop_scroll 横向 left/right 滚轮消息、LH-160 Windows探针teardown进程树清理加固、LH-161 project_checks测试临时目录/后台job teardown加固、LH-162 后台job有界等待/真实LSP目录teardown稳定性加固、LH-163 browser_interact 新增 double_click(selector)、LH-164 browser_interact press 扩展编辑/导航键、LH-165 browser_interact 新增 scroll_down/up(selector)、LH-166 browser_interact fill 空字符串清除可编辑字段、LH-167 code_navigation真实LSP fixture清理重试、LH-168 observation/preset真实测试清理窗口加固、LH-169 desktop_send_key 增加 Space、LH-170 browser_interact press 增加 Space、LH-171 browser_interact press 增加 PageUp/PageDown、LH-172 browser_interact 新增横向 scroll_left/right(selector)、LH-173 desktop_send_key 增加 PageUp/PageDown/Insert、LH-174 browser_interact 新增 right_click(selector)、LH-175 browser_interact 新增 hover(selector)、LH-176 browser_interact 新增 drag(selector,to_selector)、LH-177 新增 JSON/CSS/HTML 可配置真实语言服务器预设、LH-178 新增 C# csharp-ls 真实语言服务器预设、LH-180 新增 YAML yaml-language-server 预设、LH-181 新增 Bash bash-language-server 预设、LH-183 新增 PHP Intelephense 预设、LH-185 C6纯domain manifest Map decoder最小切片、LH-186受限JSON decoder（重复键拒绝）、LH-187默认关闭的只读 manifest 审计工具、LH-188 ADR0013纯domain元数据TraceRecord前置模型、LH-189 trace元数据Map codec、LH-190有界单行JSON codec、LH-191有界单调行批次decoder、LH-192显式只读trace元数据文件reader、LH-193 Windows-first原子新建trace元数据writer、LH-194显式opt-in ModelGateway trace metadata decorator、LH-195 app opt-in trace capture/close export、LH-196 bounded recorder retention、LH-197 真实 loopback trace E2E 测试、LH-198 只读 trace 元数据回放 CLI、LH-199 聊天 CLI 显式 trace capture 接线、LH-200 捕获创建前预检导出目标、LH-201 代码模式 CLI 显式 opt-in 滚动摘要压缩、LH-202 代码工具统一应用实时 R4 输出截断、LH-203 adapters 真实工具测试并发稳定配置、LH-204 CLI 预算校验提前与受控退出、LH-205 trace 旁路记录真实压缩决策、LH-206 CLI 显式 `SLH_PROFILE` 配置、LH-207 CLI profile 开关显式 env/flag 覆盖、LH-208 真实 gopls 测试调用 60s 合理超时预算、LH-209 CLI legacy 预算/系统提示环境变量补齐、LH-210 Dockerfile/Containerfile 可信 LSP 预设、LH-211 可信自定义 LSP `file_names`、LH-212 CLI legacy `SLH_PROVIDER`、LH-213 Prisma 内置 LSP 预设、LH-214 Svelte 内置 LSP 预设、LH-215 Vue/GraphQL LSP 调查（未接入）、LH-216 CLI 显式 `--profile` flag、LH-217 Vimscript 内置 LSP 预设、LH-218 run_check 显式 JUnit XML 报告摘要、LH-219 coverage_summary 只读 JaCoCo XML、LH-220 真实 UIA 测试异步树等待预算、LH-221 coverage XML 根元素路由、LH-222 coverage_summary 只读 Clover XML、LH-223 run_check JUnit XML 路径边界回归、LH-224 coverage XML BOM/max_files 边界回归、LH-225 真实 JaCoCo 0.8.13 报告验证、LH-226 slh_chat --list-profiles 只读目录、LH-227 slh_trace --summary-only 只读摘要、LH-228 两个 CLI 的 --version、LH-229 slh_trace --json 聚合摘要、LH-230 TOML 内置 preset（真实 taplo 验证）、LH-231 slh_chat --list-profiles --json
> 已完成（C4 已确认 C：A/B 均落地，LH-95/LH-96）；部分截图/完整 CUA 与 C5 其余项待继续。** 用户已批准本次编程助手长程目标。原始文本 Harness 五步、
> Stage B 运行时基础、两模型验证、持久化/密钥/UI 已落地；详见 [路线图](docs/roadmap.md)。
>
> 第一阶段只围绕两个目标模型：云端 **DeepSeek V4.1 Flash**（`deepseek-v4.1-flash`）
> 与本地 **Qwen4-35B-A3B**（`qwen4-35b-a3b-ud-iq4_xs`，通过 Strata 的 OpenAI
> Responses 兼容端点）。云端 normal-v6 与本地 cloud_strong transfer 四 arm × 3 重复
> 均 `gate_met`；本地摘要默认开启获用户批准（仍可 `SLH_SUMMARY=0`）。
>
> 当前目标是 SLH 编程 Harness：C1 只读理解 + C2 受控编辑/统一 bash + C3 项目检查/证据 + C4 只读观察（headless DOM/Windows 窗口枚举/UIA AX 树/浏览器错误诊断/无障碍树/只读截图）+ LH-95/LH-96 逐调用审批、受控浏览器与 Windows UIA 输入已落地；
> 接下来是截图/更完整 CUA、长任务/可选插件。**三 PC 平台统一 bash；Windows 必须安装 MSYS2/Git Bash，缺失时
> 明确失败并给修复指引，不退回 cmd/PowerShell。**
>
> C4 受控输入已获用户 2026-12-21 明确确认 **C（A、B 都做，全部授权）**：
> [ADR 0010（已接受）](docs/decisions/0010-c4-controlled-input-proposal.md)。LH-95 已交付
> 逐调用审批 seam（domain broker + UI panel + CLI prompt）与 `browser_interact`
> （隔离 headless click/fill/press，每次批准/拒绝零动作/清理）；LH-96 交付
> Windows UIA 输入 `desktop_interact`（显式 hwnd+进程 allowlist+唯一元素 Invoke/ValuePattern.SetValue，逐调用审批、value 脱敏、COM 清理）。

核心文档：
[路线图](docs/roadmap.md) ·
[工程宪法/设计原则](docs/design-principles.md) ·
[方法论](docs/methodology.md) ·
[架构](docs/architecture.md) ·
[需求基线](docs/requirements-baseline.md) ·
[质量证据](docs/quality.md) ·
[四家开源 Harness 调研报告](docs/references/open-source-harness-prompt-and-code-system-research.md)。

## 为什么是 SLH

本地与云端模型各有速度、成本、质量约束。每多塞一段无关上下文，都可能让首 token
更慢、召回更差；每个常驻工具 schema 都在消耗注意力与费用。SLH 不造模型、不做推理
引擎，专注：

1. **精简 Harness**：稳定 system 前缀、真实滚动摘要、工具输出截断、预算与成本可见；
   工具/提示只在需要且真实可用时出现。
2. **透明 UI**：真实 usage/速度/压缩/上下文构成，可调策略，诚实的错误/空态/取消；
   所有用户配置本地持久保存，profile 可快速选择。
3. **可信执行（Stage C 主线）**：文件/搜索/编辑/统一 bash/测试/审批/沙箱/可回放
   证据；逐步纳入浏览器与 PC 自动化，不把未实现的工具写成提示词或假按钮。

冲突时按 [design-principles.md](docs/design-principles.md) 的优先级：安全/权限/
正确性/真实证据 → 效率与节省 → 精简提示词与工具契约 → 六端一套代码 → UI 透明 →
可长期演进。完整哲学/原则/工作方法见 [methodology.md](docs/methodology.md)。

## 支持平台

| 类别 | 目标平台 | 当前状态 |
| --- | --- | --- |
| 桌面 | Windows 10/11 | Windows 10 22H2 上 Release 构建通过；Windows 11 未在本机验证 |
| 桌面 | macOS 27+ | 仅 Apple Silicon（M 系列）；平台壳存在，当前主机未构建验证 |
| 桌面 | Ubuntu 26.04+ | Flutter `linux` 壳；仅面向该基线，未构建验证 |
| 移动 | Android | 平台壳存在，未构建/真机验证 |
| 移动 | iOS | 平台壳存在，当前主机未构建验证 |
| 移动 | HarmonyOS（鸿蒙） | 计划后续支持；当前无平台壳/工具链 |
| Web | 不支持 | 无 Web 平台壳，不作为发布目标 |

**Windows Bash 前置条件**：进入 code 工具阶段前，Windows 必须安装 MSYS2 或 Git for
Windows（Git Bash），并由运行时验证真实 bash、路径/引号/进程清理/exit code。未安装时
不支持 code 模式；不存在 cmd/PowerShell 或 WSL 静默替代。Linux/macOS 使用同一 bash
工具语义；实际平台矩阵与版本在 Stage C 任务卡中再确认。

当前状态说明：Windows DPAPI 密钥库已在这台 Windows 主机实现/测试；macOS/Linux/
Android/iOS 的 OS 安全存储适配器尚未实现，界面会诚实显示不可用（可用环境变量），
不会把明文密钥落盘。会话消息历史仍不持久化（只在内存）。

## 现在有什么

### 只读与受控编辑代码助手（Stage C1/C2，2026-12-20）

- 环境变量 `SLH_WORKSPACE=<绝对路径>` 或设置对话框“只读代码工作区”开启只读模式；
  `SLH_CODE_READONLY=0` 可关闭。开启后使用 `code_readonly.v1` prompt，暴露 6 个
  有界只读工具：`read_file`（行号/offset/limit）、`list_directory`、`glob`、`grep`、
  `git_status`、`git_diff`；输出经真实 Runner 回到模型，UI 显示真实工具调用行。
- workspace AGENTS.md/QWEN.md/CLAUDE.md 层级加载（项目根→cwd，去重/预算/来源，
  连接/重新保存工作区时刷新快照），不执行项目脚本；路径 canonicalize 拒绝越界/
  symlink 逃逸；无写工具/无 shell/无网络。工作区路径持久化到 settings.json；
  不把工作区内容上传到任何非模型服务（只作为提示/工具结果发送给已配置模型）。
- C1 边界/指令/多步循环/持久化测试已通过；真实模型 C1 结果与正式审批策略仍待补。

### 文本对话 Harness 与模型

- Flutter 应用、六目标平台壳与严格分层：`slh_domain` / `slh_contracts` /
  `slh_adapters` / `slh_ui` / `apps/slh_app`；导入防火墙机器检查。
- `slh_domain`/`slh_contracts`：`TokenCount`、`Budget`、`Usage`、`Message`、
  `SessionState`、`AssembledPrompt`、`CompressionResult`、sealed `ModelEvent`、
  `CancelToken`，以及 `PromptAssembler` / `ContextManager` / `ModelGateway` 三接口。
- `slh_adapters`：`agentic_harness 2.2.0`（精确版本、hosted）；封装真实 Runner、
  流式事件、上下文 Manager、usage 校准与两 gateway；vendor 类型只在
  `lib/src/harness/`。`OpenAiResponsesGateway` 与 `AnthropicGateway` 是仅有的
  两个标准模型协议；本地 Strata 走 OpenAI Responses 兼容端点，不是第三 provider。
- 运行时 **model profile**（`apps/slh_app/assets/model_profiles.json`）：
  `cloud-deepseek-v4.1-flash` 与 `local-qwen4-35b-a3b-strata`；`SLH_PROFILE` 选择，
  显式 `SLH_*` 覆盖，未知/缺 endpoint/prompt 版本时 fail-closed；无 profile 保留
  legacy env 启动。
- 版本化提示资产（`assets/prompts/prompt_profiles.json`）：`cloud_strong.v1` 固定
  稳定指令与摘要指令；稳定前缀 R3 / 摘要动态区分离；摘要提示注入 gateway/
  context manager，而非散落字符串。
- `slh_app` CLI：`apps/slh_app/bin/slh_chat.dart` 流式、多轮、Ctrl+C 取消、usage
  来源标注；另有 model capability/quality runner（见 docs）。凭据只从环境读取或
  Windows DPAPI vault 读取，不写日志。

### UI、配置与持久化

- Prism / Lightfield · **Iris / Midnight Iris** 双主题；三栏（会话 252 / 对话 /
  上下文 308）与窄屏底部导航；DSH 式统一图标时间线、用户块、折叠思考/真实工具行、
  真实 usage/推理速度/上下文仪表盘；消息本地 `HH:mm` 时间戳。
- GFM Markdown：`flutter_markdown_plus 1.1.0` + `markdown 7.4.0`（表格、引用、
  任务列表、嵌套列表、链接、强调、删除线等）；代码块继续走 `highlight_fork 1.1.0`
  （194 grammar / 19 类主题 token + 语言标签）。
- 随包多语言字体：Noto Sans + Noto Sans SC/TC/JP/KR + JetBrains Mono（SIL OFL 1.1；
  许可证在 `packages/slh_ui/assets/fonts/OFL-*.txt`），不依赖系统字体；约 52MB
  资产已被 Windows Release 构建验证。
- 策略：稳定前缀固定；滚动摘要与工具输出截断是实际开关/阈值（上下文面板），
  摘要通过真实 `ContextManager` + 保真提示 + 确定性 digest + fail-closed；用户已批准
  硬回退零/总体下降 ≤3% 门槛（证据限制见 [quality.md](docs/quality.md)）。低层
  `ContextStrategyConfig` 安全默认关闭，app 默认开启已获批；本地摘要默认开启亦获批。
- **设置对话框**（对话页顶栏 `app-settings-button`）：快速选择 profile、编辑 endpoint
  与 API key（write-only、不回显）、清除已存密钥、主题 switch、当前策略摘要；
  生成中禁止切换 profile；缺配置给出明确错误。
- **本地持久化**（`apps/slh_app/lib/src/local_settings_store.dart`）：主题、当前
  profile、非敏感 endpoint、策略（摘要开关/阈值/保留数、截断开关/字符上限）写入本机
  `settings.json`（Windows `%LOCALAPPDATA%\slh_app`；macOS/Linux 各自约定目录），原子写
  + 损坏容忍；**设置文件无 key**。**Windows DPAPI 密钥保险箱**
  （`secret_vault.dart`）以当前用户 `CryptProtectData` 加密保存每 profile 密钥，
  重启可读、磁盘无明文；其他平台诚实 unavailable。详细见
  [ADR 0006](docs/decisions/0006-local-persistence-and-secret-vault.md)。
- capability manifest / 分层 switch / 硬预算账本纯 domain 骨架已落盘（默认关闭、
  拒绝原子不扣账），当前**没有安装/启用任何 MCP、ACP、多 agent、后台、长期记忆或
  轨迹能力**；UI 不放假开关；后台任务卡仍是诚实空态。

### 已知限制（必须如实呈现）

- **C1/C2/C3 + C4 只读观察 + LH-95/LH-96 受控浏览器/Windows UIA 输入与逐调用审批 + C5a 工作台最小切片已实现**：只读 6 工具 + `edit_file`/`write_file`（read-before-edit、
  sha256 陈旧检测、原子替换、路径 containment）+ `bash`（Windows MSYS2/Git for
  Windows 前置、缺则指引、cwd/timeout/exit code/stderr/spill、无 TTY；Windows 超时先转内存后台 job（`bash_job` status/wait/kill 查看/等待/显式终止），再用 Dart FFI Win32 Job Object 收尾，无 PowerShell helper）+ `project_checks`
  （manifest 命令发现：Dart/Flutter、Node scripts、pytest、Cargo、Go，LH-35 新增
  .NET/Maven/Gradle；LH-75 可用可信环境 JSON `SLH_PROJECT_CHECKS` 声明 manifest
  门控的自定义语言检查，错误配置 fail-closed，详见 ADR 0009）+ `run_check`
  （exit code/timeout/attempts≤2/失败 hints/JSON+stdout/stderr 本机 evidence；
  LH-32 内置 test check、LH-33 Node test/Jest/Vitest 追加 `test_summary`/
  `failed_tests` 结构化摘要 + evidence `test_summary`，LH-36 增 dotnet-test
  en/zh xUnit 摘要；LH-34 可选 `test_filter` 让内置 Dart/pytest/Go/Cargo 仅重跑
  匹配用例并安全单引号传参，LH-37 再扩展 dotnet `--filter`、Maven `-Dtest=`、
  Gradle `--tests`，LH-38 为可识别 node-* test 脚本（Node --test/Jest/Vitest，
  npm/pnpm）通过包管理器转发原生过滤参数，LH-39 保存每次 attempt 的日志与
  结构化摘要（attempts[].stdout_log/test_summary；人读 attempt N 摘要），见
  quality §4.59/§4.60/§4.61/§4.66；LH-40 用 ignored 真实 Maven 3.9.11/Gradle
  9.9.4 验证 maven-test/gradle-test 的 filter pass/fail；LH-41 增 Maven/Gradle
  失败计数与失败名 `test_summary`（真实 run_check 验证），LH-42 增已配置
  CTest 构建树 `ctest-test` 发现与 `-R` 过滤（真实 CMake fixture 验证），LH-43
  增 CTest 计数/失败名 test_summary（真 run_check 验证）；LH-218 可显式 `junit_xml_path` 只读最终已有 JUnit XML 报告（测试用例级 failed/passed/skipped 摘要，缺失/畸形不伪造并报 `junit_xml_error`），见 §4.67–§4.70/§4.309；
  `code_diagnostics`（edit 工具面只读；Dart 文件/目录或无 manifest 的默认仍用
  真实 `dart analyze --format machine`，见 quality §4.34；LH-24 起非 Dart 用同一
  可信 LSP server：等待首个 `textDocument/publishDiagnostics`，事件
  severity→ERROR/WARNING/INFO、真实 code/message/file:line:column、文件
  SHA-256、min_severity/max_items/timeout 过滤/截断/总预算、错误路径/混合
  server/超时明确 error；只读不改 hash。LH-29 起显式非 Dart 文件可带目录，
  目录或无 paths 会按固定 manifest 优先级（go.mod/Cargo/Python/tsconfig/
  C/C++）选 server 并扫描匹配源文件，**每次最多 20 个文件**，超限/空匹配明确
  error；LH-30 起这些多文件共用**一次 LSP 会话**（initialize 一次、逐文件
  didOpen 等首个 publishDiagnostics，减少逐文件启动 server）；LH-31 新增
  opt-in `all_languages:true` 可在一个调用内按可信 server 分组非 Dart 文件并
  共享 timeout/max_items/输出预算（Dart 不混组；默认 false 旧行为不变）；
  见 quality §4.51/§4.56/§4.57/§4.58）。
  `code_symbols`（仅 edit 工具面、只读；真实 Dart language server LSP
  documentSymbol 大纲：name/kind/range/selection/detail/container + 文件 SHA-256，
  `max_items` 1–100、`timeout_ms` 1000–60000、输出≤12000 字符；见 quality §4.35）。
  `code_definition` / `code_references`（edit 工具面只读；真实 LSP
  `textDocument/definition` / `references`，1-based line/column 输入、1-based
  range/selection 目标、目标 workspace 文件 SHA-256、include_declarations、
  max_items/timeout_ms 与 ≤12000 字符；见 quality §4.36）。LH-44 再增只读
  `code_implementation`（真实 `textDocument/implementation`，Dart 接口/抽象方法
  与 Go gopls 实现定位实测；见 quality §4.71）。LH-45 增只读
  `code_type_definition`（真实 `textDocument/typeDefinition`，Go gopls 实测；
  Dart 测试位置返回空，见 §4.72）。LH-46 增只读 `code_signature_help`（真实
  `textDocument/signatureHelp`，Dart 调用点签名/参数/文档/active 索引实测，
  见 §4.73）。LH-48 增只读 `code_call_hierarchy`（prepare + incoming/outgoing
  calls，Go gopls 实测；见 §4.75）；LH-55 加可选 `max_depth` 1..3 多层树
  （max_items 总节点预算/祖先环保护；depth1 旧输出保持；见 §4.82）。LH-57 增只读
  `code_type_hierarchy`（prepareTypeHierarchy + supertypes/subtypes，Go gopls
  实测；见 §4.84）。LH-61 增只读 `code_selection_range`（selectionRange 嵌套
  语法范围链，Go gopls 实测；见 §4.88）。LH-62 增只读 `code_folding_range`
  （foldingRange 折叠范围，Go gopls 实测；见 §4.89）。LH-66 增只读 `code_inlay_hints`
  （gopls 实测类型/参数提示与范围/预算；见 §4.93）。LH-49 增只读 `code_document_highlights`
  （同文件出现范围与 text/read/write 类别，Dart 实测；见 §4.76）。LH-50 以真实
  TypeScript/pyright 复验新增工具，确认 capability 缺失时 fail-closed（TS 无
  callHierarchy、pyright 无 implementation）；见 §4.77。
  `code_completion`（edit 工具面只读；LH-23 起按扩展名选择真实 LSP server，
  内置 Dart/Go/C/C++ 等 presets 或 `SLH_LSP_SERVERS`；`textDocument/completion`
  + Dart analyzerStatus/documentSymbol barrier；label/kind/detail/insert、
  is_incomplete、source SHA-256、max_items/timeout_ms、≤12000 字符；LH-83 起
  按 resolveProvider 有界只读 resolve documentation/additionalTextEdits 计数，
  不输出 data/编辑文本、不插入/不写文件；见 quality §4.37/§4.50/§4.109）。
  `code_rename_preview`（edit 工具面只读；LH-25 起按 path 扩展名选可信 LSP
  server：真实 `textDocument/rename` 只返回重命名预览，不应用/不写文件；.dart
  new_name 保持 Dart 标识符校验，其他语言非空、≤200、无空白/控制字符；files/
  ranges/newText、目标 SHA-256、max_items/timeout_ms、≤12000 字符；
  见 quality §4.37/§4.52）。
  `code_rename_apply`（edit 工具面可写、readOnly=false；LH-25 起按扩展名选可信
  server；真实 LSP rename 的 text edits；所有受影响文件都必须先 read_file 且
  hash 匹配、source hash 一致；UTF-16 range 验证、倒序应用、`_atomicWrite`、
  read-back、失败回滚、`_originals`/restore_file 支持、hash 更新；不应用 resource
  ops/任意 WorkspaceEdit/不写 workspace 外；见 quality §4.38/§4.52）。
  `code_workspace_symbols`（edit 工具面只读；LH-23 起可选 `path` 源文件选择
  多语言 server 并 didOpen 作 seed + 有界 documentSymbol barrier；LH-28 省略
  path 时按 pubspec/go.mod/Cargo.toml/Python manifests/tsconfig/C/C++ manifests
  固定优先级自动选语言并自动选 seed，全部缺失回退 Dart；真实 LSP
  `workspace/symbol`：query/max_items/timeout_ms、kind/name/container/range/
  相对路径、查询时目标与 seed SHA-256、Summary/截断 ≤12000 字符；LH-89 起
  opt-in `all_languages:true`（不与 path 同用）按可信 server 分组，每组一个
  workspace seed、顺序查询并共享总预算；见 quality §4.39/§4.50/§4.55/§4.115）。
  `code_format`（edit 工具面、可写；LH-25 起按 path 扩展名选可信 LSP server：
  真实 `textDocument/formatting`，tabSize2/insertSpaces；`dry_run` 默认 false；
  dry_run 只读预览无需 read/不写；apply 需 read-before-edit+hash、写入前复核、
  `_atomicWrite`、read-back、`_originals`/restore_file、更新 observed hash；
  Dart 等 analyzer idle，其他 server 按自身响应；见 quality §4.40/§4.52）。
  `code_actions`（edit 工具面只读；LH-24 起按 path 扩展名选择可信 LSP server；
  真实 `textDocument/codeAction`，path+1-based line/column、可选 end_line/
  end_column；Dart 等 analyzerStatus idle，非 Dart 等首个 publishDiagnostics
  后传 context diagnostics；输出候选 title/kind/preferred/edits/files/command、
  Summary/截断 ≤12000 字符；**只预览不应用任何 edit/command**；见 quality §4.41/§4.51）。
  `worktree_list` / `worktree_create` / `worktree_remove`（edit 工具面；list 只读，
  create/remove 写：workspace 必须是 git top-level；name 安全 slug；固定
  `.slh-worktrees/<name>` + 新分支 `slh/<name>`；真实 `git worktree add/list/remove`；
  remove 无 --force、dirty 拒绝、保留 branch；不改 tracked 文件，仅必要时追加
  `.git/info/exclude`；不 merge/commit/push；见 quality §4.42）。
  `project_checks` / `run_check` 增加可选 `workdir`（workspace 相对目录，默认根；
  containment/symlink 校验、必须目录）：从 worktree 发现 manifest 检查并在该 cwd
  运行，evidence `cwd` 指向 worktree；默认行为兼容；见 quality §4.43）。
  `git_status` / `git_diff` 新增可选 `workdir`（workspace 相对目录，默认根）：
  在 worktree 内运行真实 git status/diff；`git_diff` 的 path 相对 workdir 并对
  越界/不存在错误；默认行为兼容；见 quality §4.44）。
  LH-51 增只读 `git_log`：newest-first 短 hash/日期/作者/主题，支持 workdir、
  现有 path 过滤与 max_items 1..100（默认20），≤16000；无 pager/不改工作区；
  见 quality §4.78。LH-52 增只读 `git_show`：显式 rev 的 commit 元数据 +
  有界 patch（或 stat_only），支持 workdir/path、拒绝 option-like rev；
  见 quality §4.79。LH-53 增只读 `git_blame`：path/start_line/max_items
  有界行历史（短 hash/作者/日期/行文本）；见 quality §4.80。LH-56 为 `git_diff`
  增可选 `stat_only:true` 只返回 diffstat；见 quality §4.83。LH-63 为 `git_diff`
  增可选 `rev` 比较（安全 rev 校验，兼容 staged/stat_only）；见 quality §4.90。
  LH-67 为 `git_diff` 增 `name_only`（仅路径，与 stat_only 互斥）；见 §4.94。LH-59 增只读
  `git_branch_list`（本地分支/current 标记/short hash/upstream、max_items）；
  见 quality §4.86；LH-64 增 `include_remotes` 与 detached HEAD 提示；见 §4.91。
  LH-65 增只读 `git_tag_list`（标签/目标短 hash/类型/日期/主题）；见 §4.92。
  LH-68 增只读 `git_merge_base`（safe left/right、--all、full hash、max_items）；见 §4.95。
  LH-69 为 `git_log` 增 `author`/`grep` 单行过滤；见 §4.96。
  LH-70 为 `git_log` 增 `since`/`until` 日期过滤（交由 git 解析）；见 §4.97。
  LH-71 为 `git_diff` 增 `ignore_whitespace`（git --ignore-all-space）；见 §4.98。
  LH-72 为 `git_show` 增 `name_only`/`ignore_whitespace`（互斥/兼容 rev/path）；见 §4.99。
  LH-73 增多模态：`MessageImage`/`Message.images`（PNG/JPEG/WebP/GIF、≤16 MiB、
  每消息≤4、仅 user）、token 每图粗估 1200；网关/ContextManager/OpenAI Responses/
  Anthropic 图片传导；只读 `read_image`、`browser_screenshot` 自动附 PNG；
  CLI `--image`（单 prompt、最多4张）。本地 Strata Qwen 严格13/13截图识别+
  `read_image`/`browser_screenshot` 真实工具循环通过；旋转90°为已知边界限制；
  见 §4.100。
  LH-74 补齐多模态 UI/能力：composer 图片选择（Windows 原生 GetOpenFileNameW；
  Linux zenity/macOS osascript fallback 未实测）、待发缩略图/移除/错误、
  图片-only发送、用户气泡显示、下轮历史图片与 image token composition；
  `ModelProfile.supportsImages`（本地 Qwen true/云端 false）→ vision gating 与
  `SLH_VISION` 覆盖；CLI 交互 `/image`/`/images`/`/clear-images`；当时 280 测试；
  见 §4.101。
  LH-75 增可信 `SLH_PROJECT_CHECKS` 注册任意语言项目检查：只从用户进程环境读
  JSON（不读工作区）、严格字段/字符集/上限校验、manifest 相对发现目录门控、
  内置 id 冲突/坏 manifest fail-closed；`run_check` 复用既有 bash/timeout/
  evidence 管道；LH-78 为 test 自定义项增加可选 `test_filter_template`；
  仍无内置自动摘要；见 §4.102/§4.105、ADR 0009。
  LH-76 增只读 `code_document_links`（真实 `textDocument/documentLink`，有界
  range/target/tooltip/hash；不打开或抓取 target）和 `code_lenses`（真实
  `textDocument/codeLens`，仅按能力有界 `codeLens/resolve` 补标题；永不执行
  command、不输出 arguments/data）；按扩展名选可信 LSP server，仅在 edit 工具面
  暴露，不写文件/不改 hash；真实 gopls 3 链接/2 透镜与 fake resolve/能力缺失/
  畸形证据；见 §4.103、ADR 0008 补记。
  LH-77 修复 WorkspaceEdit resource operations：`code_rename_preview`/
  `code_actions` 只读报告 create/rename/delete 资源操作（不再静默忽略）；
  `code_rename_apply` 遇任意资源操作在写入前整体拒绝，不会只应用部分文本编辑；
  严格解析 URI/options/kind，畸形/未知 kind fail-closed；不实现资源操作应用；
  见 §4.104、ADR 0008 补记。
  LH-78 给 `SLH_PROJECT_CHECKS` 的 `kind:"test"` 自定义项增加可选
  `test_filter_template`：单行 ≤4096、恰好一个 `{filter}`；`run_check.test_filter`
  使用既有 shell 单引号转义替换，防注入且只作一个参数；无模板仍拒绝、无 filter
  仍执行原命令；evidence 记录展开后命令与原 filter；见 §4.105、ADR 0009 补记。
  LH-79 给 `SLH_LSP_SERVERS` 增加可选 `manifest_files`（可信 marker 文件列表）；
  `code_workspace_symbols` 省略 path 与 `code_diagnostics` 目录/no paths 可自动
  选择任意自定义语言 server 并 seed/扫描，fake LSP 实测 `Gemfile` 自动选择；
  不新增工具/schema/prompt/权限；见 §4.106、ADR 0008 补记。
  LH-80 为 `code_actions` 增加有界只读 `codeAction/resolve`：仅 server 声明
  `resolveProvider` 时对缺 edit/command 的 action 最多按 `max_items` 补齐；
  显示 edit 数量/文件/资源操作/command id，不回显 arguments/data，绝不执行/应用；
  非对象响应 fail-closed；见 §4.107、ADR 0008 补记。
  LH-81 为 `code_document_links` 增加有界只读 `documentLink/resolve`：仅 server
  声明 `resolveProvider` 时对缺 target 的链接按 `max_items` 补 target/tooltip；
  不显示 data、不打开/抓取 target、非对象响应 fail-closed；见 §4.108、ADR 0008。
  LH-83 为 `code_completion` 增加有界只读 `completionItem/resolve`：按能力对前
  `max_items` 项补 documentation/detail 与 additionalTextEdits 计数；不显示 data
  或额外编辑文本、不应用任何补全/不写文件；畸形响应 fail-closed；见 §4.109。
  LH-84 增只读 `coverage_summary`：解析 workspace 内已有 LCOV 文本报告
  （SF/DA/BRDA，≤8MiB）汇总行/分支覆盖与最差文件/未覆盖行样本；不运行测试或
  coverage 工具、不打开引用源文件、不写文件，畸形/越界 fail-closed；
  见 §4.110。
  LH-85 让 `coverage_summary` 按内容识别并解析 Go `go test -coverprofile`
  文本（mode set/count/atomic），汇总 statement 覆盖/最差文件/≤8 未覆盖块，
  路径只作标签、不打开源文件、不运行 Go、畸形 fail-closed；见 §4.111。
  LH-86 让 `coverage_summary` 解析 `coverage.py json` 的 `coverage.json`
  （statement/branch totals、missing_lines），按内容识别、严格校验、路径脱敏、
  不运行 Python/不打开源文件；见 §4.112。
  LH-87 让 `coverage_summary` 解析 Istanbul `coverage-final.json`（statementMap/s
  派生行覆盖、branchMap/b 分支），严格校验/区间合并/路径脱敏，不运行 JS/TS
  工具、不打开源文件；见 §4.113。
  LH-88 修复 `coverage_summary` 对带 UTF-8 BOM 报告的分派/JSON 解析；四种格式
  统一前置剥离单个 U+FEFF，字节 SHA-256 仍按原文件，见 §4.114。
  LH-89 为 `code_workspace_symbols` 增加 opt-in `all_languages:true`：扫描
  workspace 源文件，每个有匹配文件的可信 server 取一个 seed，顺序分组查询并
  共享 max_items/timeout/输出预算；见 §4.115。
  LH-90 让 `run_check` evidence 增加 `flaky` 布尔，仅正常路径 passed 且
  attempts>1 为 true，并在输出标注 `flaky: true (passed on attempt ...)`；
  普通 PASS/FAIL/background 语义不变；见 §4.116。
  LH-91 为 LH-89 `all_languages` 增加真实 Dart+Go 回归：临时 workspace 同有
  Dart `lib/app.dart` 与 Go `main.go`，本机 Dart LSP/gopls 两组分组/seed 查询
  成功返回 `WidgetDart`/`Widget`；见 §4.117。
  LH-92 将 `coverage_summary` 单报告读取上限从 2 MiB 提高到 8 MiB（共享常量
  `maxCoverageReportBytes`，仍 canonical/UTF-8/字段/输出有界）；>2MiB 有效
  LCOV fixture 成功、8MiB+1 仍拒绝；见 §4.118。
  LH-93 为 `coverage_summary` 增加 Cobertura XML：受限 XML 扫描（拒绝 DTD/
  未知实体/错配标签），以 line hits 与 condition-coverage 计算行/分支覆盖；
  真实 Python `coverage xml` 验证；见 §4.119。
  LH-94 补强 Cobertura XML 测试：第 5 种格式加入 UTF-8 BOM 回归，覆盖单引号
  属性/逆序属性、注释与 PI 跳过等合法边界；无生产改动，见 §4.120。
  LH-95（用户确认 C，AB 都做）：新增 domain `SlhInputApprovalBroker` 逐调用审批
  seam（无 surface/取消/重叠/异常 fail-closed）、`browser_interact`（仅
  edit+observe+`SLH_BROWSER_INTERACT=1`；隔离 headless 1..8 个 click/fill/press，
  每次明确批准后才启动，拒绝零请求，文本脱敏，跨域停止/超时清理）以及 UI 审批
  panel/CLI 交互确认与 `code_workspace.v11`；见 §4.121。Windows UIA 切片 B 待续。
  LH-96 按 ADR 0010 的 C 授权交付 Windows UIA 切片 B：`desktop_interact` 仅
  edit+observe+`SLH_DESKTOP_INTERACT=1`+有效 `SLH_DESKTOP_ALLOWLIST`（进程名
  大小写不敏感、截断/去重、畸形整体拒绝）暴露；显式可见 hwnd+至少一个精确
  automation_id/name/class_name/control_type，组合 AND、恰好唯一且未触碰遍历
  预算；先逐调用审批，再重验窗口身份，仅调用 InvokePattern.Invoke 或
  ValuePattern.SetValue（无原始键鼠/坐标/焦点）；disabled/offscreen/password/
  readOnly/不支持模式/歧义/缺失/预算截断 fail-closed；value 脱敏；COM 释放/
  20s isolate 超时。真实 Win32 探针 BUTTON→`Invoked 1`、EDIT SetValue→
  `Edit=UIA hello` 验证；拒绝零状态、allowlist 错零审批、found2/found0；
  见 §4.122。
  LH-97 加固 browser_interact 验收：fill 在初始 value=old 的输入上替换后仍得
  Ada Lovelace；真实非法/缺失 selector 报错且后续动作未执行；`while(true)` 页面
  在 timeout_ms=1000 下 1s 返回超时并说明已关闭临时浏览器；跨域专用最小页保持
  停止剩余动作验证；见 §4.123。
  LH-98 扩展 Windows 探针：password EDIT(ES_PASSWORD)、read-only EDIT
  (ES_READONLY)、disabled BUTTON；真实测试 password 审批前拒绝（0批准）、
  read-only 批准后平台拒绝、disabled 审批前拒绝，现有真实 invoke/SetValue 保持；
  见 §4.124。
  LH-99 修复 `_Win32UiaSession.lookup` 节点预算：每访问节点计 visited，
  超 maxNodes/无预算子节点 set truncated 并先取 sibling 再 Release；测试 maxDepth1/
  maxNodes3 选择后部 Disabled action 返回 truncated 且 matches 空；见 §4.125。
  LH-100 修复成功结果 final URL/title/AX 可回显 fill 原文：对本次 fill text
  原文与 URL 编码变体单次 regex 替换为 `<redacted>`（URL/title/AX name），
  真实成功用例输出 title/saved 均 `<redacted>` 且无 Ada Lovelace；见 §4.126。
  LH-101 新增真实同源 GET 表单 E2E：fill Ada Lovelace + click submit 后服务端
  收到解码值，final URL `?q=<redacted>`、title/AX `Results for <redacted>`/
  `results for <redacted>`，无原文/`+`/`%20` 编码变体；见 §4.127。
  LH-102 发现最小化窗口 UIA 子控件 IsOffscreen 仍为 false 且 Invoke 可成功；
  新增 user32 IsIconic 绑定 `isWin32WindowMinimized`，desktop_interact 审批前/
  批准后拒绝最小化窗口（不自动恢复/激活），真实 minimized 探针零审批零动作；
  见 §4.128。
  LH-103 修复 compact 全量门禁捕获的真实并发串扰：Windows `_runBash` 临时
  脚本名仅 pid+微秒可碰撞，第二个命令覆盖第一个；追加 Random.secure 32位
  nonce；新 Future.wait 16并行 bash 唯一输出回归（旧实现 i3 得到 i4）；见 §4.129。
  LH-104 broker 批准时用测试 FFI user32 ShowWindow(6) 最小化探针，desktop_interact
  返回 minimized after approval/no action、approvals1、UIA tree 无 Invoked；
  批准后第二 guard 真实竞态覆盖；见 §4.130。
  LH-105 修复 bash 大输出 spill 文件同样仅时间戳命名的并发覆盖：共享随机实例
  改为 `_bashTempRandom`，spill 加32位 nonce；12并行大输出回归旧实现 i0 读到
  i6 内容、修复后路径互不相同且含自身文本；见 §4.131。
  LH-106 审计 run_check evidence base 仅 id+时间戳可并发覆盖；追加共享
  Random.secure 32位 nonce，新并行2 run_check evidence 路径互异回归（旧命名
  单次未复现碰撞，按代码审计加固）；见 §4.132。
  LH-107 checkpoint_create id 原仅 UTC 微秒，跨进程可同目录覆盖；baseId 加
  Random.secure 32位 nonce，fallback 基于 baseId 修正累积后缀；8并行 create
  id 互异/清理回归（旧竞态未做跨进程稳定复现）；见 §4.133。
  LH-108 将最小化 guard 下沉 performWin32UiaAction：创建 session 前与 lookup 后
  复核 IsIconic，抛 Win32ObservationException；真实最小化探针直接调用平台函数
  被拒且无 Invoked；见 §4.134。
  LH-109 broker 批准前用测试 FFI SetWindowTextW 改探针标题，desktop_interact
  返回 changed identity after approval/no action、approvals1、UIA tree 无 Invoked；
  见 §4.135。
  LH-110 修复 domain broker 在 handler pending 时 dispose()/cancel 后迟到的
  approved 仍被接受；await 后检查 disposed/cancelled 返回 denied，真实单测覆盖；
  见 §4.136。
  LH-111 UI `startNewSession` 在审批 pending 时先 settle denied new_session 再取消/
  重置；新 UI 测试覆盖新会话后 decisions denied、面板清除、stream 清理；见 §4.137。
  LH-112 broker surface generation：clearHandler/setHandler 后旧 pending handler
  迟到 approved 被拒 approval_surface_closed；domain 单测覆盖；见 §4.138。
  LH-113 补强 LH-111 UI 回归：ApprovalGateway(forwardCancel:false) 模拟真实工具
  不传 cancel token，新会话 pending 由 startNewSession 主动 settle 成 new_session；
  旧生产代码该测试 15s 超时未完成，修复后通过；见 §4.139。
  LH-114 审批结算后立即清空 `_pendingApprovalDecision`；旧 stream finally 仅在
  仍拥有 activeAssistantId 时 settle stream_ended；新跨会话立即再次审批测试；
  见 §4.140。
  LH-115 探针移除 EDIT WS_VSCROLL、新增独立 SCROLLBAR，真实 UIA 树产生
  offscreen `UpPageButton`；desktop_interact 审批前 offscreen 拒绝零审批；见 §4.141。
  LH-116 限制 browser_interact URL ≤2048字符/无ASCII控制字符，schema
  maxLength同步、审批 target singleLine；长 URL/换行 pre-approval 零审批；见 §4.142。
  LH-117 把 URL ≤2048字符/无控制字符/schema maxLength 推广到 browser_snapshot、
  diagnostics、screenshot、accessibility_tree；共享 helper/4工具遍历回归；见 §4.143。
  LH-118 desktop_interact 审批 target 窗口标题 clamp200/进程名120、matched/UIA
  字段120、reason120；真实长标题5000探针 request 有界且零动作；见 §4.144。
  LH-119 browser_interact 增 opt-in `screenshot:true`：click/press 计划审批后
  CDP 抓有界 PNG 临时 artifact/附 image content；fill 计划拒绝；真实截图测试；见 §4.145。
  LH-120 观察截断按 UTF-16 代理对安全（high surrogate 不拆），snapshot 直接
  substring 路径同修；真实 emoji 边界 max_chars=1000..1003 测试通过；见 §4.147。
  LH-121 workspace_read_only_tools head/tail 安全截断（bash summary/output、LSP
  singleLineClip、workingSetDynamicContext）；emoji working_set 截断测试；见 §4.148。
  LH-122 ToolOutputTruncator/LSP stderr/test parser/workspace 剩余直接切片改用
  安全 head/tail；emoji truncator 300 chars 测试通过；见 §4.149。
  LH-123 审计收尾：win32_desktop `_windowTitle` 300上限与 slh_quality answer
  4000 摘要改为代理对安全 head；真实 'A'+'😀'*250 标题测试通过；见 §4.150。
  LH-124 只读 browser_screenshot normal/element/full_page 三路径名追加
  Random.secure 32bit nonce；4并发真实截图路径互异回归；见 §4.151。
  LH-125 browser_interact 截图成功后回调登记临时 path；批准后失败/超时立即删
  已登记或晚到的本次 artifact，成功保留；真实成功截图测试重跑；见 §4.152。
  LH-126 提取 ScreenshotArtifactTracker（新 Dart 文件，arch 75）；2个临时文件
  状态测试覆盖成功保留/失败清 pending/晚到 record 即删/缺失路径容错；见 §4.153。
  LH-127 browser_interact 在审批前检查 Chrome/Edge executable；缺失即 error 并
  提示安装/SLH_BROWSER_PATH，零审批/零输入；新不依赖本机浏览器测试；见 §4.154。
  LH-128 真实 approved browser_interact screenshot → HarnessModelGateway →
  FakeModelClient 下一请求 ToolResultBlock ImageBlock PNG bytes==artifact 测试；见 §4.158。
  LH-129 domain SlhInputApprovalRequest 构造器强制 toolName 合法/target与每action
  非空≤4096无ASCII控制字符/1..32 actions/总≤16384，非法抛 ArgumentError；新域
  边界测试 + UI审批测试保持；见 §4.160。
  LH-130 desktop_interact selectors 改 `_hasAsciiControl` 拒全部ASCII控制字符
  （含tab），文案准确；validation cases 增 tab case；见 §4.161。
  LH-131 browser_interact click/fill selector 改 `_hasAsciiControl` 拒全部 ASCII
  控制字符（含tab），URL检查复用helper；新增tab/newline selector负例；见 §4.162。
  LH-132 工具返回图像经 ToolOutput.structured → ModelToolCallFinished.images →
  ChatToolCall.images → UI 展开「工具截图」真实 Image.memory 展示（domain/UI
  widget tests + gateway assertions）；见 §4.163。
  LH-133 UI controller 两轮发送回归：工具事件图像保留在 UI entry 的 toolCalls，
  后续 prompt/history 所有 messages.images empty、无 tool-role 消息；见 §4.166。
  LH-134 `_toolResultImages` 直接传 Uint8List/List<int>，避免
  `List<int>.from` 额外整图复制，保留 MessageImage 内部一次规范化；见 §4.167。
  LH-135 新内部 screenshot_png_bounds helper（arch75→76）统一 browser_screenshot
  normal/element/full_page + interact 四条路径 width/height>0且≤16384；新1测试/
  新测试文件（format145→147）；见 §4.168。
  LH-136 hasValidPngIhdrHeader 检查完整33-byte signature+IHDR chunk length13；
  4条截图路径替换旧24-byte header helper；新header test，354 tests；见 §4.169。
  LH-137 hasValidPngIhdrHeader 增 IHDR chunk CRC32 校验（标准表）；header fixture
  真实CRC/wrongCRC拒绝；真实浏览器回归；见 §4.172。
  LH-138 只读 browser_screenshot selector 改 `_hasAsciiControl` 拒 tab/CR/LF 等；
  新增 pre-launch table test（不启动浏览器）；见 §4.173。
  LH-139 用户确认 macOS/Linux暂缓、Windows-first其他全部确认推进；desktop_interact
  新 toggle action（TogglePattern.Toggle，无value，真实checkbox两次切换）；见 §4.175。
  LH-140 新 select action（SelectionItemPattern.Select，无value，真实radio
  BM_GETCHECK checked状态）；见 §4.176。
  LH-141 测试稳定化：project_checks后台输出轮询等待、gopls links/lenses显式60s、
  real screenshot仅超时重试一次；无生产变化；见 §4.177。
  LH-142 desktop_interact 新 expand/collapse（ExpandCollapsePattern slots3/4，无
  value；真实 COMBOBOX expand打开状态 + collapse在collapsed调用成功；见 §4.178）。
  LH-143 desktop_interact add_to_selection/remove_from_selection（SelectionItem
  slots4/5）；真实 multiselect LISTBOX GETSELCOUNT 1→2→1；见 §4.179。
  LH-144 新内部 win32_desktop_screenshot.dart（arch76→77）GDI PrintWindow/BitBlt+
  PNG编码；新只读 desktop_screenshot（observe Windows，explicit hwnd，无输入/
  激活/workspace写；374 chars description；真实probe PNG artifact）；见 §4.180。
  LH-145 仅新像素解码test：手工PNG chunks+ZLibDecoder IDAT解480x460→alpha255/
  颜色数>5 filter0；验证非空白真实窗口像素；见 §4.181。
  LH-146 仅失败路径test：minimized probe/stale hwnd error且temp artifact目录
  无新增文件；见 §4.182。
  LH-147 RECT字段Uint32→Int32，负x真实窗口截图成功回归；见 §4.183。
  LH-149 真实4并发 desktop_screenshot各自PNG/路径集合4互异（Random nonce）；
  test-only见 §4.185。
  LH-150 gated desktop_send_key（Windows+desktopInteract gate）；PostMessageW
  Enter/Tab/Escape 单键逐调用审批/allowlist/窗口重验；真实probe Key Enter/Tab状态；
  新platform源arch77→78/format148→149；见 §4.186。
  LH-151 gated desktop_click(hwnd,x,y)客户端左键单次消息/审批/边界/窗口重验；见 §4.187。
  LH-152 gated desktop_type_text WM_CHAR有界脱敏文本/审批/窗口重验；见 §4.188。
  LH-153 desktop_click新增optional left/right/middle enum，真实三按钮状态；见 §4.190。
  LH-154 gated desktop_drag客户端四坐标/审批/窗口重验，真实held move状态；见 §4.192。
  LH-155 gated desktop_scroll ±120 WM_MOUSEWHEEL单格/审批/客户区/窗口重验；见 §4.193。
  LH-156 desktop_send_key枚举扩Backspace/Delete/Left/Right/Up/Down/Home/End；见 §4.195。
  LH-157 desktop_click optional left double_click真实DoubleClicked状态/right拒绝；见 §4.202。
  LH-158 仅test：CLI无allowlist不暴露raw desktop五工具，gated全暴露；见 §4.203。
  LH-159 desktop_scroll四方向，left/right为WM_MOUSEHWHEEL真实状态；见 §4.204。
  LH-160 仅test：_stopProbe Windows taskkill /T /F整树+真实窗口消失回归；见 §4.205。
  LH-161 仅test：project_checks temp delete重试+ hanging job kill teardown；见 §4.207。
  LH-162 仅test：workspace后台job kill teardown+有界wait，LSP目录删除重试；见 §4.209。
  LH-163 browser_interact新增double_click(selector) CDP clickCount1/2，真实页面double1；见 §4.210。
  LH-164 browser_interact press新增Backspace/Delete/方向/Home/End，真实ArrowRight/Backspace；见 §4.211。
  LH-165 browser_interact scroll_down/up(selector) CDP mouseWheel±120真实scrollTop；见 §4.213。
  LH-166 browser_interact fill text空清除editable（固定Backspace/redacted0 chars）；见 §4.215。
  LH-167 仅test：code_navigation 12处真实LSP fixture teardown改60×100ms重试；见 §4.216。
  LH-168 仅test：observation/preset teardown retry扩至60×100ms；见 §4.218。
  LH-169 desktop_send_key+Space vk32，真实WM_CHAR Typed空格证据；见 §4.220。
  LH-170 browser_interact press Space真实onkeydown StaticText Space；见 §4.221。
  LH-171 browser_interact PageUp/PageDown vk33/34真实Space,PageDown日志；见 §4.223。
  LH-172 browser_interact scroll_left/right CDP deltaX±120真实scrollLeft；见 §4.225。
  LH-173 desktop_send_key PageUp/PageDown/Insert vk33/34/45真实Key状态；见 §4.228。
  LH-174 browser_interact right_click#ctx真实context1事件；见 §4.231。
  LH-175 browser_interact hover#hov真实mouseover hovered1；见 §4.236。
  LH-176 browser_interact drag#dragme→#drop真实dragged1（两端滚动后稳定坐标）；见 §4.238。
  LH-177 registry新增JSON/CSS-LESS-SCSS/HTML可信server presets；temp真实服务器符号/诊断通过；见 §4.242。
  LH-178 registry新增C# csharp-ls preset；temp0.30.0真实符号/诊断/hover通过；见 §4.244。
  LH-180 registry新增YAML preset；`.unknown`夹具保留未知扩展反例；temp真实符号/零诊断通过；见 §4.248。
  LH-181 registry新增Bash/Shell preset；temp真实符号/零诊断通过；见 §4.250。
  LH-183 registry新增PHP Intelephense preset；temp真实符号/零诊断通过；见 §4.253。
  LH-185 ADR0012 C6纯domain manifest Map严格decoder与7 tests；见 §4.258。
  LH-186 JSON重复键/深度/节点/UTF8边界与代理拒绝+6 tests；见 §4.260。
  LH-187 `capability_manifest_audit` edit+observe+env gate默认不注入，只读摘要/sha；见 §4.262。
  LH-188 ADR0013纯domain元数据TraceRecord模型+5 tests；仍无capture/sink/replay；见 §4.267。
  LH-189 TraceRecord JSON-compatible map codec +5 strict tests；见 §4.269。
  LH-190 单行≤4KiB/重复顶层键拒绝 JSON line codec；见 §4.271。
  LH-191 批≤2000记录/≤1MiB/index递增行批次decoder；见 §4.273。
  LH-192 显式路径只读trace文件reader（非工具，≤1MiB）；见 §4.275。
  LH-193 Windows-first原子新建trace writer primitive（非工具/非自动采集）；见 §4.277。
  LH-194显式opt-in ModelGateway metadata decorator+4 fake tests；见 §4.279。
  LH-195 app OptInTraceCapture接入chat_bootstrap（显式env+新路径，close导出）；见 §4.283。
  LH-196 recorder保留≤2000/1MiB并有界计入dropped；无rotation；见 §4.285。
  LH-197 真实 loopback Responses SSE→显式 trace capture 导出测试；见 §4.288。
  LH-198 只读 trace 元数据摘要/时间线 renderer + `bin/slh_trace.dart <file>`（无模型/网络/工具/写文件）；见 §4.289。
  LH-199 `slh_chat.dart` 显式 `SLH_TRACE_CAPTURE=1`+新 `SLH_TRACE_EXPORT_PATH` 包装/close 导出，默认零文件；见 §4.290。
  LH-200 捕获创建前预检目标已存在/缺失父目录/目录目标，CLI 在 gateway 前退出64，writer 仍二次防竞态；见 §4.291。
  LH-201 代码模式 CLI 显式 `SLH_SUMMARY=1` 复用真实 `ContextManager` 滚动摘要，默认关，阈值/保留消息可配置；见 §4.292。
  LH-202 修复 R4 策略仅覆盖子代理：所有普通代码工具输出经实时 `toolOutputTruncationPolicyProvider` 截断；CLI 增 `SLH_TOOL_TRUNC=1` opt-in；见 §4.293。
  LH-203 adapters 包级 `dart_test.yaml` 将默认并发2/base timeout60s，真实 LSP/浏览器套件默认命令无失败 282 通过；见 §4.294。
  LH-204 CLI 在任何 I/O/gateway 创建前校验 `--context-window`/`--max-output-tokens` 预算，非法组合受控退出64而非未捕获异常；见 §4.295。
  LH-205 trace 经 `recordingContextManager` 旁路记录真实 `compressionDecision`（本地估算/消息净数，不含摘要原文），UI/CLI opt-in 捕获接线；见 §4.296。
  LH-206 CLI 支持显式 `SLH_PROFILE`：读取 model_profiles/prompt 资产，应用 gateway/model/endpoint env/预算/prompt/策略默认，显式 flag 可覆盖；未知/缺项 fail-closed；见 §4.297。
  LH-207 CLI profile 下 `SLH_THINKING`/`SLH_SUBAGENTS`/`SLH_ALLOW_PRIVATE_HTTP`/`SLH_REASONING_EFFORT` 显式 env 覆盖 profile 默认，flag 优先；真实请求体验证；见 §4.298。
  LH-208 `multi_language_lsp_test` 的未显式 timeout 真实工具调用默认补 schema 允许的 60s（生产默认20s不变、显式 timeout 用例不变）；见 §4.299。
  LH-209 CLI 支持 `SLH_CONTEXT_WINDOW`/`SLH_MAX_OUTPUT_TOKENS`/`SLH_SYSTEM_PROMPT`（flag > env > profile/默认；非法预算 env fail-closed）；见 §4.300。
  LH-210 新增 Dockerfile/Containerfile 内置 LSP 预设与精确 basename 路由；临时真实 `docker-langserver@0.15.0` symbols/诊断通过；见 §4.301。
  LH-211 可信 `SLH_LSP_SERVERS` 支持可选 `file_names`（非空 basename 数组，可与 extensions 并用/替代、language_ids 可分别映射）；见 §4.302。
  LH-212 CLI 支持 `SLH_PROVIDER`（flag > env > profile gateway > openai；app 同款别名；非法 env 受控退64）；见 §4.303。
  LH-213 内置 Prisma LSP 预设（`.prisma`，`prisma-language-server --stdio`，临时真实 server symbols/诊断通过）；SQL server Node24 不兼容未接入；见 §4.304。
  LH-214 内置 Svelte LSP 预设（`.svelte`，`svelteserver --stdio`）；临时真实 0.19.2 symbols/真实警告/解析错误通过；见 §4.305。
  LH-215 调查 Vue/GraphQL：Vue 真实调用 30s 超时；GraphQL 启动成功但 0 symbols、坏 query 无诊断；均未接入内置；见 §4.306。
  LH-216 CLI 增加显式 `--profile <id>`（优先于 `SLH_PROFILE`，复用 profile 加载/校验；真实 loopback 验证模型切换与未知/空值退64）；见 §4.307。
  LH-217 内置 Vimscript LSP 预设（`.vim`，`vim-language-server --stdio`，真实诊断通过；符号返回0且如实标注）；XML/Solidity 候选未接入；见 §4.308。
  LH-218 `run_check` 新增可选 `junit_xml_path`（最终尝试后只读工作区 JUnit XML ≤1MiB；junit-xml failed/passed/skipped 摘要；缺失/畸形如实 `junit_xml_error`）；见 §4.309。
  LH-219 `coverage_summary` 新增只读 JaCoCo XML（标准 DOCTYPE 安全跳过；按 sourcefile line 统计行/分支、按最差覆盖排序、不读源文件/不运行工具）；见 §4.310。
  LH-220 真实 UIA 测试异步树轮询预算 5s→10s（仅测试常量/13循环，生产/断言不变）；见 §4.311。
  LH-221 `coverage_summary` XML 路由按真实根元素而非 `<report` 子串（跳过注释/DOCTYPE），补 Cobertura/JaCoCo 注释与 BOM 回归；见 §4.312。
  LH-222 `coverage_summary` 新增只读 Clover XML（stmt 行覆盖 + 文件级 branch metrics；Cobertura 失败后 Clover fallback；不读源/不执行工具）；见 §4.313。
  LH-223 回归 JUnit XML 路径边界：越界路径/超大/畸形只报 unavailable、不泄露/不伪造；BOM 合法报告识别；见 §4.314。
  LH-224 回归 JaCoCo/Clover BOM 与 max_files=2 截断：3文件只显示最差2、说明/摘要/报告 bytes 保持；见 §4.315。
  LH-225 用真实 Java 25+官方 JaCoCo 0.8.13 agent/CLI 生成 XML，真实报告经 coverage_summary 得 lines7/9、branch3/4、uncovered_lines=3,11（与聚合 counter 一致），产物脱敏固化为 fixture；见 §4.316。
  LH-226 `slh_chat --list-profiles` 读取已有 profile 资产并按 id 列出公开字段（不含密钥/endpoint）、无需模型请求/API key；见 §4.317。
  LH-227 `slh_trace --summary-only` 省略时间线但完整校验输入与输出覆盖全部记录的摘要；路径前后均可放 flag，坏文件仍65；见 §4.318。
  LH-228 `slh_chat --version` / `slh_trace --version` 输出版本（共享常量与 pubspec 同步测试）并退出0，不读资产/密钥、不联网；见 §4.319。
  LH-229 `slh_trace --json` 输出固定 schema 的聚合 JSON（counts/token来源sums/compression；无时间线/记录字段/原文），完整校验与退出码不变；见 §4.320。
  LH-230 新增 built-in TOML preset（.toml→toml，taplo lsp --no-auto-config stdio，SLH_TOML_LANGUAGE_SERVER_PATH）；临时真实 0.10.0 验证 symbols/合法0诊断/坏 TOML 真实 ERROR；见 §4.321。
  LH-231 `slh_chat --list-profiles --json` 固定 schema `slh.cli.model_profiles.v1` 按 id 输出公开字段；单独 --json/坏资产退64；见 §4.322。
  LH-232 LuaLS 3.19.4 调查：真实 symbols 9/9 可用，但合法无诊断文件 diagnostics 两次30s timeout（坏文件真实 ERROR）；不接入内置 preset；见 §4.323。
  LH-233 既有 Bash/Shell preset 真实验证：bash-language-server 5.8.1 + shellcheck 0.12.0 坏脚本返回 SC1073/SC1010/SC1050/SC1072、合法0诊断；installHint 补 shellcheck 依赖并加强原测试；不新增 preset；见 §4.324。
  LH-234 Bash/Shell diagnostics 在可信 PATH 缺 shellcheck 时 fail-closed 可操作错误，不再 false-clean；依赖存在不阻断；见 §4.325；LH-235 网络恢复后已补跑真实 Bash E2E 通过（2s，无代码变更）。 LH-240 在 HEAD 上全量门快照通过（498/format184/arch95；Windows Release 4.5s；见 §4.330）。
  LH-241 `slh_chat --model-profiles <path>` 显式模型 profile 资产路径，优先于 SLH_MODEL_PROFILES；list/正常 profile选择共用，缺失fail-closed；见 §4.331。
  LH-243 真实 pytest 9.1.1 JUnit XML（pass/fail/skip）固化为 sanitized fixture，经 run_check → junit-xml failed1/passed1/skipped1 与 test_sample::test_fails；见 §4.333。
  LH-246 --model-profiles 真实 loopback profile 请求 E2E：显式临时 profile 的 model sentinel 被真实 /v1/responses 接收并输出 mock 文本；见 §4.336。
  LH-248 working_set 新增 red_list结构化避坑字段（§4.338）；LH-249 只读trace UI设计；LH-250 新增只读 TraceMetadataSummaryPanel纯展示组件（§4.340）；LH-251 app组合根注入trace loader，设置对话框可显式输入本地路径只读查看trace摘要/时间线（§4.341；无自动扫描/写入/恢复）。
  LH-253–254 C6 capability catalog 只读审计+重复 manifest id 拒绝；LH-257 ADR0014 首切片会话内 staged manifest（不落盘/不注入/不执行）；LH-258–260 声明安装存储库（显式 store 的 install/list/uninstall/upgrade，sha256(id).json、≤64KiB严格decoder、canonical containment、原子/备份回滚、损坏fail-closed；仍仅声明副本）；LH-261–263 `slh_capabilities` CLI（显式 --store 的 list/install/upgrade/uninstall，0/64/65/66，全部命令 --json 统一 schema slh.capabilities.v1）；LH-264–265 设置对话框只读声明查看器（id/version/kind/sha256/stored/enabled=false/executed=false，无写操作）；LH-266 纯domain `CapabilityActivationGate` 审批会话租约（复用 SlhInputApprovalBroker，无surface/denied/cancel/dispose fail-closed，仅状态无执行/注入/wiring）；LH-267–268 trace 时间线 `--kind` 筛选（CLI/只读UI，摘要仍全记录）。**C6 真实安装启用执行/隔离/审批宿主仍未实现**；ADR0014已接受但按分片。
  **C6只读manifest审计用法**：先显式确认本地声明可信边界，再以
  `SLH_CODE_MODE=edit SLH_OBSERVE=1 SLH_CAPABILITY_MANIFEST_READ=1`（或对应
  edit+observe opt-in）启用 `capability_manifest_audit(path)`；路径必须在当前
  workspace 内、单个现有UTF-8 JSON≤64KiB。仅返回schema/预算/权限/摘要与sha256
  等有界元数据，不回显prompt片段原文/证据内容，不安装、启用、执行插件，不把
  guidance写进prompt；默认、readonly、缺observe/opt-in时零工具注入。ADR0012仍是
  Proposed的只读切片，真实插件宿主/来源签名/卸载/UI未实现。
  `apply_edits`（edit 工具面，可写；真实原子批量精确编辑：1–50 个
  `{path, old_string, new_string, replace_all?}`；全部先校验、按输入顺序在内存
  文本替换；要求每个文件 fresh read_file/hash；`_atomicWrite`+read-back+失败逆序
  回滚+`_originals`/restore_file+成功后更新 observed hash；输出≤12000；
  见 quality §4.45）。
  `apply_patch`（edit 工具面，可写；标准 unified diff（git diff 风格 `---`/`+++`、
  `@@` hunk，支持多文件多 hunk）；逐行 exact context 校验、read-before-edit/hash
  预检、`_atomicWrite`+read-back+失败逆序回滚+`restore_file`；支持 `--- /dev/null`
  新建、`+++ /dev/null` 删除、`\ No newline at end of file`、CRLF 源保持 EOL；
  拒绝 rename/二进制/fuzzy；见 quality §4.46/§4.47）。
  `code_hover`（edit 工具面只读；真实 LSP `textDocument/hover`，1-based
  line/column；heading/source hash/可选 range/真实 markdown 类型签名与文档；
  No hover isError=false；不写文件/不改 `_observedHashes`；见 quality §4.48）。
  LH-22 起 `code_symbols` / `code_definition` / `code_references` / `code_hover`
  不再只限 `.dart`：工具按扩展名选择真实 LSP server（内置 Dart、Go/gopls、
  C/C++/clangd、Rust、Python、TypeScript；已验证 Dart/Go/C/C++），用户放入
  **进程环境** `SLH_LSP_SERVERS` 的 JSON 可添加任意语言的 LSP server（不读
  工作区配置、不走 shell、不新增依赖/常驻进程）。LH-23 把 `code_completion`
  （按 path 扩展名）与 `code_workspace_symbols`（可选 path）纳入多语言；LH-24
  再纳入 `code_actions` 与 `code_diagnostics`（非 Dart 用显式文件）；LH-25
  纳入 `code_format`、`code_rename_preview` 与 `code_rename_apply`（保留
  read-before-edit/hash/原子写/回滚）。见
  [ADR 0008](docs/decisions/0008-language-server-registry.md) 与 quality §4.49–§4.52。
  默认设工作区仍是只读；设置 `SLH_CODE_MODE=edit` 显式同意编辑/bash/检查执行并切
  `code_workspace.v6`（`SLH_OBSERVE=1` 时 `code_workspace.v10`）。真实 Runner 多步循环/临时 Dart analyze PASS/FAIL 证据已测试；
  另外 `working_set` 持久化长任务目标/决策/下一步/约束（设 `SLH_WORKING_SET_CONTEXT=1` 时可作为 opt-in 有界动态上下文注入，默认关；stablePrefix 不变），`restore_file` 可回滚当前会话
  首次 edit/write（新文件删除、外部改动拒绝）；`checkpoint_create`/`checkpoint_list`/
  `checkpoint_restore` 可持久快照显式文件并在新会话恢复（不触碰 git、不删快照外文件）；`checkpoint_delete` 按显式 id 删除本工作区自己的持久快照（不自动 GC、不删 workspace 文件）；设置对话框现在持久化 codeEdit/codeObserve
  开关（不再只靠环境变量）。`SLH_OBSERVE=1` 额外暴露只读 `browser_snapshot`（headless
  DOM）、`desktop_list_windows`（窗口标题 + hwnd）与 `desktop_accessibility_tree`
  （Windows UIA 有界 AX 树，depth/nodes/chars 上限、20s 超时、无输入/激活/截图；LH-5 后窗口枚举/UIA 均走 Dart FFI，无 PowerShell 调用）；
  `browser_diagnostics` 在隔离 headless 浏览器读取一个显式 http(s) URL 的 console
  错误/警告、未捕获异常、失败请求和 HTTP≥400 响应摘要（每类≤20条、1s 观察窗，
  不收集 body/header/cookie）；`browser_accessibility_tree` 对同一显式 URL 输出有界
  role/name 无障碍 outline（`max_depth` 0–8、`max_nodes` 1–200、`max_chars`
  1000–16000，ignored/噪声节点折叠，超出标 Truncated）。`browser_screenshot` 对显式
http(s) 页面保存隔离 headless PNG 到系统临时 screenshot 目录，返回路径/bytes/宽高/sha256
（width 320–3840/height 200–2160、16MiB 上限、失败清理产物；不输入/不读本地文件/不改 workspace）；
LH-54 加可选 `full_page:true` 通过 CDP 捕获完整可滚动页面高度（≤16384px、仍只读）；
LH-58 加可选 `selector` 捕获单个元素 bounding-box PNG（与 full_page 互斥）；
LH-60 将非法 CSS selector 的 JS 异常明确诊断为 `Invalid CSS selector`（不再误报 no match）。
  **正式逐调用审批、完整用例级测试解析/coverage 生成与自动解析、LSP resource operations/全仓格式化、键鼠控制/完整 CUA、子代理尚未实现**；
  不提供假 demo。
- 官方 OpenAI 官方端点/Anthropic 端点的 live 验证未做；完成的是云端 DeepSeek
  兼容端点、本地 Qwen/Strata 真实验证与 mock-HTTP 测试。
- macOS/Linux/Android/iOS 的 shell/路径/构建/安全存储/UI 自动化尚未实测，Windows
  通过不代表其他平台通过；HarmonyOS 未开始。
- 质量结论受一次运行、无 seed 等统计限制；详见 [docs/quality.md](docs/quality.md)。
- 应用标识 `dev.slh.*`、图标/发布渠道尚未正式定案；Web 永久不作为目标。

## 快速开始

### 环境

已在本机验证：Flutter 3.50.1 stable、Dart 3.14.0、Windows 10 22H2。各目标平台需要
各自工具链；Windows shell/code 阶段还必须先安装 MSYS2 或 Git for Windows（Git Bash）。

```bash
# 仓库根
flutter pub get
dart run tool/check_architecture.dart
flutter analyze
dart format --output=none --set-exit-if-changed apps/slh_app/lib apps/slh_app/bin apps/slh_app/test packages tool

# Flutter 测试要从各包自己的目录运行（material_ui 测试资产原因）
(cd packages/slh_domain && dart test)
(cd packages/slh_contracts && dart test)
(cd packages/slh_adapters && dart test)
(cd packages/slh_ui && flutter test)
(cd apps/slh_app && flutter test)

# Windows 启动 / Release 构建
(cd apps/slh_app && flutter run -d windows)
(cd apps/slh_app && flutter build windows)
```

最近全量验证（2026-12-22 LH-289 后）：**534 测试通过**（domain 95、contracts 2、adapters 310、
UI 48、app 79），格式 207 文件、架构 107 文件 0 违规、analyze 无问题、
Windows Release 构建成功。未来以实际命令重新验证，不把本段当永久保证。

### 通过界面配置模型（推荐）

在本地 shell 设置私有环境变量后启动：

```bash
# 云端：base URL/key 不入库；变量名见 docs/config/README.md
SLH_PROFILE=cloud-deepseek-v4.1-flash \
  SLH_CLOUD_BASE_URL="$SLH_CLOUD_BASE_URL" SLH_API_KEY="$SLH_API_KEY" \
  flutter run -d windows
# 或本地 Qwen/Strata：SLH_STRATA_BASE_URL / STRATA_API_KEY 由本地 shell 提供
SLH_PROFILE=local-qwen4-35b-a3b-strata flutter run -d windows
```

也可以不设置 profile，在应用顶栏打开 **“模型与密钥设置”**：快速选择 profile、填写
endpoint/API key，点“保存并应用”。之后重启会恢复选择与密钥。显式环境变量仍可覆盖
profile 默认；真实 endpoint/key 不提交到仓库、不写日志。

legacy 用法（无 `SLH_PROFILE`）：`SLH_PROVIDER=openai`（默认）或 `anthropic`、
`SLH_BASE_URL`、`SLH_MODEL`、`SLH_API_KEY`、`SLH_CONTEXT_WINDOW`、
`SLH_MAX_OUTPUT_TOKENS`、`SLH_SUMMARY`、`SLH_SUMMARY_THRESHOLD`、`SLH_SUMMARY_KEEP`、
`SLH_TOOL_TRUNC`、`SLH_TOOL_MAX_CHARS`、`SLH_SUBAGENTS`、`SLH_THINKING`、
`SLH_REASONING_EFFORT`、`SLH_ALLOW_PRIVATE_HTTP`、`SLH_SYSTEM_PROMPT`。详见
[docs/config/README.md](docs/config/README.md)。本地/私网凭据只能用于本地端点；
私网明文 HTTP 需显式 opt-in，云端默认不允许。

### 多语言 LSP（可选，LH-22–LH-194）

`code_symbols` / `code_definition` / `code_references` / `code_implementation` / `code_type_definition` / `code_signature_help` / `code_call_hierarchy` / `code_type_hierarchy` / `code_selection_range` / `code_folding_range` / `code_inlay_hints` / `code_document_highlights` / `code_hover` /
`code_completion` 按 path 扩展名选择真实 LSP server；`code_workspace_symbols`
用可选 `path` 指定语言（LH-28 起省略时自动按常见 manifest 选语言/自动 seed，
都不识别才回退 Dart）；`code_actions` / `code_format` /
`code_rename_preview` / `code_rename_apply` 按 path 扩展名选择；
`code_diagnostics` 对非 Dart 使用显式文件/目录或按 manifest 自动扫描（同一
server、每次最多 20 个文件、LH-30 起多文件共享一个 LSP 会话；LH-31
`all_languages:true` 可按多 server 分组并共享预算）。写工具仍要求
read-before-edit/hash 校验/原子写/失败回滚；preview/dry_run 不写文件。内置 presets：Dart、Go（`gopls`）、C/C++（`clangd`）、Rust
（`rust-analyzer`）、Python（`pyright-langserver --stdio`）、TypeScript/JavaScript
（`typescript-language-server --stdio`）、JSON（`vscode-json-language-server --stdio`）、
CSS/SCSS/LESS（`vscode-css-language-server --stdio`）、HTML
（`vscode-html-language-server --stdio`）、C#（`csharp-ls`）、YAML（`yaml-language-server --stdio`）、Bash/Shell（`bash-language-server start`）、PHP（`intelephense --stdio`）、Dockerfile（`docker-langserver --stdio`，精确 basename `Dockerfile`/`Containerfile` 或扩展 `.dockerfile`）、Prisma（`prisma-language-server --stdio`，`.prisma`）、Svelte（`svelteserver --stdio`，`.svelte`）、Vimscript（`vim-language-server --stdio`，`.vim`）；找不到可执行文件会明确报错，不会自动下载。
路径可用 `SLH_DART_PATH`、`SLH_GOPLS_PATH`、`SLH_CLANGD_PATH`、
`SLH_RUST_ANALYZER_PATH`、`SLH_PYRIGHT_PATH`、
`SLH_TYPESCRIPT_LANGUAGE_SERVER_PATH`、`SLH_JSON_LANGUAGE_SERVER_PATH`、
`SLH_CSS_LANGUAGE_SERVER_PATH`、`SLH_HTML_LANGUAGE_SERVER_PATH`、`SLH_CSHARP_LS_PATH`、`SLH_YAML_LANGUAGE_SERVER_PATH`、`SLH_BASH_LANGUAGE_SERVER_PATH`、`SLH_PHP_LANGUAGE_SERVER_PATH`、`SLH_DOCKERFILE_LANGUAGE_SERVER_PATH`、`SLH_PRISMA_LANGUAGE_SERVER_PATH`、`SLH_SVELTE_LANGUAGE_SERVER_PATH`、`SLH_VIM_LANGUAGE_SERVER_PATH` 覆盖。
后三者可由外部工具 `vscode-langservers-extracted` 提供（不是本项目依赖）。

Dockerfile preset 对应外部工具 `dockerfile-language-server-nodejs`（不是本项目依赖；未安装时
明确 unavailable，不自动安装/执行 Docker）；只读 symbols/diagnostics 走既有统一 LSP 契约，
extensionless 选择内置 Dockerfile/Containerfile；custom registry 可用 `file_names` 声明其他精确 basename。
Prisma preset 对应外部工具 `@prisma/language-server`（不是本项目依赖；需 `--stdio`，未安装时明确 unavailable，不自动执行数据库/迁移命令）；同轮试过的 `sql-language-server` 在 Node 24 启动不兼容，未加入内置。
Svelte preset 对应外部工具 `svelte-language-server`（不是本项目依赖；需 `--stdio`；临时真实 0.19.2 验证 symbols/真实警告/解析错误；不自动安装/构建）。
Vimscript preset 对应外部工具 `vim-language-server`（不是本项目依赖；需 `--stdio`；临时真实 2.3.1 验证合法零诊断/坏语法真实诊断；documentSymbol 返回0，不声称符号大纲；不自动安装）。
XML `@xml-tools/language-server` 无 bin（仅库 API），Solidity 候选未声明 symbols 且坏源码无诊断，均未接入。

任意有 LSP server 的语言可从**进程环境**（不是工作区文件）添加，例如 `.py`
覆盖为 pylsp：

```bash
SLH_LSP_SERVERS='{"servers":[{"id":"pylsp","display_name":"Python (pylsp)","command":"pylsp","extensions":[".py",".pyi"],"language_id":"python"}]}' \
  flutter run -d windows
```

`command` 必填；`extensions` 与 `file_names` 至少一个非空（`file_names` 为精确 basename 的小写去重数组，最多32个，不能含路径分隔符；无扩展名文件如 `Taskfile` 可用它选择）；单 languageId 用 `language_id`，多 languageId 用
`language_ids` 映射（每个扩展名/basename 都要覆盖；key 必须在 extensions 或 file_names 中），可加 `args` 数组、
`initialization_options` 对象、可选 `display_name`；LH-27 新增可选 `settings` 对象
（回答 server 的 `workspace/configuration` section 请求）与
`wait_for_server_status` 布尔（让自定义 server 等待
`experimental/serverStatus` quiescent）；LH-79 新增可选 `manifest_files` 字符串
数组（1–16 个 workspace 相对 marker 文件，例如 `["Gemfile"]`，用于
`code_workspace_symbols` 省略 path 与 `code_diagnostics` 目录/no paths 的自动
server 选择；自定义 marker 优先于内置固定 manifest，仅做存在性检查；相对路径
校验、跨自定义 server 大小写不敏感去重）；未知字段/重复扩展/非法类型 fail-closed。
命令直接以参数数组启动（无 shell），继承当前进程环境；不要在此环境变量里放
secret。详细约束、边界与回滚见
[ADR 0008](docs/decisions/0008-language-server-registry.md)；当前列出的代码智能
工具均接入多语言（诊断的 Dart 路径仍用 analyzer）；写工具继续强制
read-before-edit/hash/原子回滚，resource ops/全仓格式化仍不支持。

真实 server 验证（LH-26 继续补齐）：gopls v0.23.0、clangd 21.1.8 验证 Go/C/C++；
pyright 1.1.414 验证 Python；typescript-language-server 6.1.0 + TypeScript 5.9.3
验证 TypeScript；rust-analyzer 1.98.1 验证 Rust（需 `rustup component add
rust-analyzer`）。这些工具只用于本地验证，不是应用依赖，也不会被自动下载。
TypeScript server 需兼容的 TypeScript 5（本机 TypeScript 7.1.2 缺少
`tsserver.js`，server 6.1.0 报找不到 TypeScript）；安装时用 `npm i -g
typescript-language-server typescript@5`。Windows 上 diagnostic URI 由 server
规范化（小写盘符/`%3A`）仍会与请求文件匹配；未配置/缺 server 仍明确 error。

### 任意语言项目检查（LH-75）

其余语言无需改 SLH 核心：把本机已有 runner 通过**可信进程环境**
`SLH_PROJECT_CHECKS` 注册，`project_checks` 会显示真实命令与来源，
`run_check` 复用同一 bash/timeout/后台/证据管道。配置不读工作区文件，最大
64 KiB、最多 64 项；未知字段、坏类型、重复 id、与已发现内置 id 冲突或
manifest 逃出发现目录均 fail-closed；错误只影响两个检查工具。

```bash
SLH_PROJECT_CHECKS='{"checks":[{"id":"ruby-rspec","kind":"test","command":"bundle exec rspec","manifest":"Gemfile","test_filter_template":"bundle exec rspec {filter}"}]}' \
  dart run apps/slh_app/bin/slh_chat.dart --workspace D:/path/to/repo \
  --code-mode edit --provider openai --model <model-id> --base-url https://your-host.example/v1 \
  'Run the relevant checks with project_checks/run_check and report failures.'
```

每项只允许 `id`（1–64 小写字母/数字/`_`/`-`，字母开头）、`kind`（1–32 同字符集）、
单行 `command`（≤4096 字符）及可选 `manifest`（≤240 字符、相对发现目录的普通
文件；省略则始终显示）。`manifest` 相对本次 `project_checks`/`run_check` 的
根或 `workdir`，不存在就不显示该项。`kind:"test"` 的自定义项还可选
`test_filter_template`（≤4096 字符单行可信命令模板，恰好一个 `{filter}` 占位符）：
`run_check.test_filter` 会用既有 shell 单引号转义把输入替换进占位符；未给 filter
仍执行原 `command`，无模板的自定义项带 filter 仍 error。`command` 是用户可信
配置、允许 shell 语法；配置本身不执行命令，只有被 `run_check` 选中时才真实运行。
不要在配置/输出里放 secret。它不读 README/AGENTS，不自动安装/下载工具，也没有
自定义项的自动结构化测试摘要。
详见 [ADR 0009](docs/decisions/0009-trusted-project-check-registry.md) 与
quality §4.102。未在本机验证 Ruby/PHP/Swift 等真实 runner；验证的是任意
manifest + 真实 bash pass/fail/evidence；LH-78 的模板筛选用真实 bash printf
与注入探针验证，见 quality §4.105。

### 只读覆盖率汇总（LH-84–LH-87）

如果已有 LCOV 报告（很多语言/测试工具的通用文本格式）或 Go coverprofile，
可直接调用只读 `coverage_summary` 查看覆盖缺口，而不必运行测试：

```json
{"path": "coverage/lcov.info", "max_files": 20}
```

它仅读取 workspace 内含 `SF`/`DA`/`BRDA` 的 LCOV 报告（≤8 MiB），输出报告
SHA-256、总文件数、行/分支 hit/found 与百分比、按最差行覆盖率排序的文件摘要、
最多 12 个未覆盖行号/文件及 `max_files` 截断。`SF` 只作为展示标签，不打开/
读取引用源文件；workspace 外绝对路径脱敏为 `basename [outside workspace]`。
不运行测试/coverage 命令、不写任何文件；目录/越界/非法 UTF-8/畸形或无 SF 的
报告 fail-closed。LCOV 支持范围仅文本行/分支摘要，不含 Cobertura/XML/HTML、
阈值 gate、diff coverage 或未覆盖函数；见 quality §4.110。

Go `go test -coverprofile=coverage.out` 生成的文本报告也受支持（按内容首个非空
行 `mode:` 自动识别）：

```json
{"path": "coverage.out", "max_files": 20}
```

Go 报告输出报告 SHA-256、`format: go coverprofile (mode: ...)`、文件数、总
`statement coverage` hit/found 与百分比、按最差 statement 覆盖率排序的文件
摘要，以及每文件最多 8 个 `uncovered_blocks`（超出显示 `(+N more)`）。它只解析
`name.go:line.col,line.col numStmt count` 的块，不打开/读取引用的 Go 源文件，
不运行 `go test` 或 coverage 工具，不写文件；空/畸形/越界/超8MiB 同样
fail-closed。Go 的 statement 覆盖与 LCOV 的 line/branch 覆盖明确分开报告；
见 quality §4.111。

Python `coverage.py` 的 `coverage json -o coverage.json` 报告同样受支持（首个
非空字符 `{` 或 `[` 时按 JSON 校验）：

```json
{"path": "coverage.json", "max_files": 20}
```

输出 Python header、报告 SHA-256、`format: coverage.py JSON`、files、总
`statement coverage` 与 `branch coverage`，按最差 statement 覆盖率排序列出
每文件 statements/branches hit/found 与百分比及最多 12 个 `uncovered_lines`
（来自 `missing_lines`）。它只读取 coverage.py JSON 的 summary counts 和
`missing_lines`，不打开/读取报告引用的 Python 源文件，不运行 Python/coverage.py，
不写文件；非法 JSON、缺 `files`/`summary`、非整数字段、hit>found、空 files、
越界/非法 UTF-8/超8MiB 均明确 fail-closed。其他 JSON 如 Istanbul summary/HTML、
V8 raw coverage 不在 coverage.py 支持范围（Cobertura XML 另由工具支持，见下）；
见 quality §4.112。

Istanbul `coverage-final.json`（Jest/nyc/Vitest 等 common format；按文件路径为
key 的 JSON map）也受支持：

```json
{"path": "coverage/coverage-final.json", "max_files": 20}
```

工具严格解析每文件的 `statementMap`/`s` 与 `branchMap`/`b`，把语句的整数行区间
合并后计算 `line coverage`（hit/found）并取区间差集前 12 个 `uncovered_lines`；
分支覆盖按 `branchMap` 对应 `b` 中各 arm 的计数统计。输出 Istanbul header、
报告 SHA-256、`format: istanbul JSON`、files、总 line/branch coverage、最差
line 覆盖率排序文件行；仍受 max_files/12000/8MiB/UTF-8/workspace containment 限制。
它不打开/读取/哈希 JS/TS 源文件，不运行 Jest/nyc/Vitest、不写文件；不完整
statementMap/s 或 branchMap/b、非法行/计数、畸形 JSON 均 fail-closed；不实现
函数覆盖、V8 raw coverage 或 Istanbul HTML/summary；见 quality §4.113。
五种格式均兼容带单个 UTF-8 BOM（U+FEFF）的文本报告：共享入口剥离前导 BOM 后
再分派/解析，报告字节 SHA-256 仍基于原始 bytes；不把 BOM 当内容或数据。

Cobertura XML（如 Python `coverage xml`、Cobertura/coverlet 报告）也受支持：

```json
{"path": "coverage.xml", "max_files": 20}
```

工具以无外部依赖的受限 XML 扫描读取 `<coverage>/<class filename>` 下
`<line number hits>` 与可选 `condition-coverage="P% (hit/found)"`，输出
`Cobertura XML coverage summary`、报告 SHA-256、`format: cobertura XML`、
files、总 line/branch coverage、按最差 line 覆盖率排序文件行及每文件≤12
`uncovered_lines`。拒绝 DTD/DOCTYPE、未知实体、错配/未闭合标签、非法行/hits/
condition counts；不解析外部实体/不访问 filename 源文件，不运行 Python 或覆盖
率工具、不写文件；≤8MiB/BOM/max_files/12000/UTF-8/workspace containment 同前。
只支持这些 line 字段，不解析根级 line-rate/branch-rate、方法/类级覆盖或通用
XML schema；见 quality §4.119。

### 只读文档链接与代码透镜（LH-76）

`code_document_links` 查询当前文件由真实 LSP 返回的文档链接：有界 1-based
range、target URI（原样报告；缺失 target 且 server 声明 `resolveProvider` 时对
前 `max_items` 项只读调用 `documentLink/resolve` 补元数据；绝不打开/抓取）、
可选 tooltip 与查询时 SHA-256。
`code_lenses` 查询真实 code lenses：返回 range、title、command id；若 server
声明 `resolveProvider`，只为缺失 command 的前 `max_items` 项调用
`codeLens/resolve` 补元数据。**两个工具都不执行命令、不写文件、不更新编辑
hash**；arguments/data 不输出，源文件不改。仅 edit 工具面按扩展名选可信 server
（内置 Dart/Go/C/C++/Rust/Python/TS，或 `SLH_LSP_SERVERS`），`max_items` 1–100、
`timeout_ms` 1000–60000，总输出 ≤12000 字符；缺 server/能力或畸形响应明确 error。
真实 gopls v0.23.0 返回 3 个链接与 2 个 `gopls.generate` 透镜；Dart 内置 server
查询成功但可为空；Rust/Python/TS 未复验这两个工具。见
[ADR 0008](docs/decisions/0008-language-server-registry.md) 补记与 quality
§4.103/§4.108。

### CLI 与质量 runner

```bash
# 只读帮助；不发网络请求
dart run apps/slh_app/bin/slh_chat.dart --help
# 单条 prompt 附加图片（可重复 --image，最多4张；PNG/JPEG/WebP/GIF，每张≤16 MiB）
# 需要模型支持视觉；本地 Strata Qwen 的实测见 quality §4.100
dart run apps/slh_app/bin/slh_chat.dart --provider openai \
  --model <vision-model-id> --base-url http://127.0.0.1:8080/v1 \
  --image .local/screenshot.png 'What error is shown in this screenshot?'
# 兼容 endpoint；key 只从环境变量提供
dart run apps/slh_app/bin/slh_chat.dart --provider openai \
  --model <model-id> --base-url https://your-host.example/v1
# 本地 loopback 无认证示例；loopback/私网 policy 仍按 ADR 0005
dart run apps/slh_app/bin/slh_chat.dart --provider openai \
  --base-url http://127.0.0.1:8080/v1 --model <strata-model-id>
# 只读查看显式本地 trace 元数据（无需 key，不调用模型/网络/工具，不写文件）
dart run apps/slh_app/bin/slh_trace.dart <local-trace-file>
# 质量 runner 与报告规则见 docs/config/ab-testing.md 和 tool/quality_reports/
```

没有 workspace 时 CLI 默认稳定 system 指令 `You are a helpful assistant.`、无代码工具；
代码模式改用版本化 prompt 并附加 workspace 指令，`--system` 可替换 base（仍保留 workspace
instructions）；`--context-window`/`--max-output-tokens` 是预算输入，不冒充精确 tokenizer。本地 Strata 目标是 OpenAI Responses 兼容端点；不新增第三 provider。

CLI 代码模式（与桌面使用同一套工具/prompt/workspace 指令）：

```bash
# 只读代码模式（默认；不会提供编辑/bash/check 工具）
dart run apps/slh_app/bin/slh_chat.dart --provider openai --model <model-id>   --workspace D:/path/to/repo --base-url http://127.0.0.1:8080/v1   'Explain the failing test without changing files.'

# 显式编辑/bash/check（以及可选只读观察）
dart run apps/slh_app/bin/slh_chat.dart --provider openai --model <model-id>   --workspace D:/path/to/repo --code-mode edit --observe   --base-url http://127.0.0.1:8080/v1   'Fix the bug using read/edit tools and verify with project tests.'
```

`--code-mode edit` 是显式同意；`--observe` 只在 edit 下有效。`--allow-private-http` 必须
显式用于私网明文端点（且强制关闭 subagents）；`--reasoning-effort <level>` 用于
OpenAI Responses。没有 `--workspace` 时 CLI 保持原普通聊天行为与默认 system prompt。
`slh_trace.dart` 只接受一个显式本地 UTF-8 JSONL 元数据 trace 文件路径（≤1 MiB、
≤2000 条），打印有界计数与事件时间线；空文件显式无记录，缺失值显示 unknown，
输出超 200000 字符时仅在记录边界截断并标 `timeline_truncated`。它不会恢复会话、
重演工具、调用模型、打开 trace 中的名称/路径或写文件；坏输入按退出码 65/66 拒绝，
且错误不回显文件原文。ADR 0013 的完整回放 UI/会话恢复/加密签名仍未实现。
`slh_chat.dart` 同样可显式设置 `SLH_TRACE_CAPTURE=1` 与一个不存在的本地路径
`SLH_TRACE_EXPORT_PATH`：只有该组合开启才包装 gateway 并在 close 时导出元数据 trace
（默认零文件；配置错误在创建 gateway 前退出 64；关闭/导出失败把结果置 1 并提示）。
创建 capture 时还会预检目标必须不存在且父目录已存在，已有文件/目录/缺失父目录会在
创建 gateway 前被拒绝，不会浪费一次完整模型调用；close 时 writer 仍二次检查，不覆盖
外部新出现的目标。它不记录 prompt/正文/工具参数或结果，不自动上传；超 2000 条/1 MiB
的整会话导出按现有 writer 拒绝，无 rotation。
代码模式 CLI 还可显式设置 `SLH_SUMMARY=1` 开启滚动摘要压缩（默认关闭，需
`--workspace`/prompt 资产；复用所选版本化提示的 summaryInstructions 与真实
`ContextManager`）。`SLH_SUMMARY_THRESHOLD`（(0,1]，默认1.0）与
`SLH_SUMMARY_KEEP`（1..1000，默认6）可调；实际压缩时 stderr 显示消息数与本地估算
变化，摘要异常 fail-closed 不静默丢历史；该 opt-in 尚无 CLI 专属 A/B 或跨平台证据。
工具输出截断策略（R4）现在也在 gateway 的统一适配层作用于所有普通代码工具，
而不只作用于 `delegate_task`；CLI 可显式设置 `SLH_TOOL_TRUNC=1` 与
`SLH_TOOL_MAX_CHARS`（256..24000，默认8000）开启清洗/头尾截断，默认关闭；
UI 已有策略开关会实际作用于代码工具，图片内容与错误分类不被截断改变。
视觉模型还可在交互模式用 `/image <path>` 给下一条消息附加图片（最多4张）、
`/images` 查看数量、`/clear-images` 清空待发图片；桌面 composer 的附件按钮仅对
`supportsImages=true` 的 profile（本地 Strata Qwen）显示，且可用 `SLH_VISION=1/0`
显式覆盖 profile 默认；图片在内存会话中随历史复用，不写盘。
真实本地 CLI 验证报告见
`tool/quality_reports/2026-12-20-code-e2e-local-qwen-cli.json`（单次 low reasoning smoke）。

## 界面截图

### 真实云端对话（历史截图，3840×2160）

浅色 Iris 线程顶部/底部：

![真实云端对话，浅色上半屏](docs/assets/chat-live-pc-16x9-light-top.png)
![真实云端对话，浅色下半屏](docs/assets/chat-live-pc-16x9-light-bottom.png)

深色 Midnight Iris 线程顶部/底部：

![真实云端对话，深色上半屏](docs/assets/chat-live-pc-16x9-dark-top.png)
![真实云端对话，深色下半屏](docs/assets/chat-live-pc-16x9-dark-bottom.png)

这些六张 `chat-live-*.png` 是策略 UI 接入前的真实云端四回合记录（8 消息、2 次
`delegate_task`、2 次真实工具调用、4 段思考）；图中右栏旧“待接入”说明是历史状态，
当前真实开关/阈值/上下文分项以本 README 与 [ui-design.md](docs/ui-design.md) 为准。
首次公开提交前仅对截图左下角 endpoint 行做了脱敏。另有
[右栏底部](docs/assets/chat-live-pc-16x9-light-context-bottom.png)、
[真实展开](docs/assets/chat-live-pc-16x9-light-expanded.png)、
[浅色分隔线细节](docs/assets/composer-divider-light.png)、
[深色分隔线细节](docs/assets/composer-divider-dark.png)。

### 本地 Qwen 深色 4K 实拍（2026-12-20）

- [Dart LRU 代码任务](docs/assets/local-qwen-code-task-dark-16x9.png)：实际耗时
  184.8s、TTFT 172.5s、prompt 108/completion 6,675、端到端 36.1 tok/s。
- [GFM Markdown 任务](docs/assets/local-qwen-markdown-task-dark-16x9.png)：实际
  25.4s、TTFT 18.1s、prompt 211/completion 810、31.9 tok/s。

> **截图内容仅为 Markdown 渲染样例**：图中“SLH 本地模型接入手册”由本地 Qwen 生成，
> 其中模型自行编造的 `python -m slh.cli ...` 等命令不是本项目接口，不能当作 SLH
> 真实文档。SLH 的 UI 是 Flutter、工具/CLI 是 Dart；该图仅展示 GFM 渲染与速度。
> 截图左下只显示“本地 Strata · LAN”，未暴露实际 endpoint；临时探针已删除，不属自动测试。

更多旧 workspace 设计图与历史截图见 `docs/assets/`；旧图不是当前功能声明。

## 架构一眼看懂

```text
apps/slh_app/                 平台壳 + composition root：
  - assets/model_profiles.json    公开 profile/窗口/策略默认值（只引用 env 名）
  - assets/prompts/prompt_profiles.json 版本化稳定/摘要提示资产
  - lib/src/chat_bootstrap.dart    真实 gateway/connection 构建
  - lib/src/app_settings_backend.dart 持久化设置 + DPAPI vault + 实时连接切换
  - lib/src/local_settings_store.dart / secret_vault.dart
  - lib/src/model_profiles.dart / prompt_assets.dart
  │
  ├──> packages/slh_ui        Flutter 展示与界面状态、设置对话框、时间戳、主题
  │           │
  │           ▼
  ├──> packages/slh_contracts  三个防火墙接口 (PromptAssembler / ContextManager / ModelGateway)
  │           │
  │           ▼
  ├──> packages/slh_domain    纯 Dart 领域模型、context/budget/token/capability 骨架
  │
  └──> packages/slh_adapters  实现层；唯一可碰 agentic_harness（lib/src/harness/**）
                └──> OpenAI Responses / Anthropic gateways、真实 context manager
```

- UI 不读 secret/不直接 IO/不创建 HTTP；请求只通过 contracts；app 负责真实实现注入。
- vendor 类型只在 `packages/slh_adapters/lib/src/harness/`；FFI 仅 app 的 DPAPI vault
  adapter 与 ADR 0007 的 `slh_adapters/lib/src/platform/` 窄例外（Win32 Job Object）；
  新依赖须经架构检查/文档/许可证记录。
- 纯 domain 已有 capability manifest（默认关闭）、分层 switch resolver、
  `CapabilityBudgetLedger`；无生产 capability 启用。
- 更详细导入规则、ADR、持久化决策见 [architecture.md](docs/architecture.md)、
  [ADR 0006](docs/decisions/0006-local-persistence-and-secret-vault.md)、
  [ADR 0007](docs/decisions/0007-win32-job-objects-in-adapters.md)。

## Roadmap 速览（唯一真源：[docs/roadmap.md](docs/roadmap.md)）

| 阶段 | 状态 | 目标/退出核心 |
| --- | --- | --- |
| Stage A 文本 Harness 地基 | 完成 | 五步基础、真实 provider/UI、摘要/截断/质量门、两模型验证 |
| Stage B 运行时基础 | 完成最小版 | profiles/prompt asset/capability 骨架；本地设置/DPAPI/设置界面/时间戳 |
| **C0 code 规划** | **完成** | 调研报告/路线/方法论；C1 prompt/tool/语料/任务卡 |
| C1 只读代码理解 MVP | **完成（2026-12-20）** | 6 个只读工具、AGENTS/QWEN/CLAUDE loader、`code_readonly.v1`、多步 Runner 循环、设置工作区持久化；不写/不 shell |
| C2 受控编辑 + bash + 验证 | **最小闭环完成（含 LH-6 超时转后台 job）** | edit_file/write_file（read-before-edit/hash/原子写）、统一 bash（MSYS2/Git Bash preflight、cwd/exit/timeout/spill、Windows 超时先转后台 job，bash_job status/wait/kill）、显式 edit consent；正式审批/显式后台启动/TTL 待后续 |
| C3 自动化测试与证据 | **最小闭环完成** | `project_checks` manifest 发现（Dart/Flutter、Node、pytest、Cargo、Go；LH-35 增 .NET/Maven/Gradle；LH-42 增已配置 CTest 构建树）、`run_check` 结构化结果/有限 retry/failure hints/JSON+logs evidence、`code_workspace.v2`；LH-32/33/36/41/43 为 Dart/pytest/Go/Cargo/Node test/Jest/Vitest/dotnet test/Maven/Gradle/CTest 追加 test_summary/失败测试名（unknown→null）；LH-39 每 attempt 独立日志与 test_summary（attempt N 人读行，background 不伪造）；LH-34/37/38/42 可选 test_filter（内置 dart/pytest/go/cargo/dotnet/maven/gradle/ctest + 可识别 Node test/Jest/Vitest，npm/pnpm）安全重跑目标用例，LH-40 真实验证 Maven/Gradle pass/fail；LH-75 以可信进程环境 `SLH_PROJECT_CHECKS` 注册任意语言 manifest/命令（严格拒绝/冲突 fail-closed、evidence 来源）；LH-78 自定义 test 项可选 `test_filter_template`（唯一 `{filter}` 占位符 + 既有 shell 单引号转义）安全筛选目标测试；无自定义自动摘要；LH-218 显式 JUnit XML 摘要、LH-219 JaCoCo XML coverage_summary；更完备的用例级解析/coverage 待后续 |
| C4 浏览器/PC 自动化 | **只读观察 + LH-95 受控浏览器输入（逐调用审批）** | `SLH_OBSERVE=1` 下只读 `browser_snapshot`/`browser_diagnostics`/`browser_accessibility_tree`/`browser_screenshot`/`desktop_list_windows`/`desktop_accessibility_tree`；LH-95 增加 domain 逐调用审批 broker + UI 审批 panel + CLI 终端确认，`browser_interact`（`SLH_OBSERVE=1` + `SLH_BROWSER_INTERACT=1`，v11）在真实单次批准后对隔离 headless 执行 click/fill/press，拒绝/无审批面零动作，文本脱敏，超时/完成清理；LH-96 增加 `desktop_interact`（`SLH_OBSERVE=1`+`SLH_DESKTOP_INTERACT=1`+有效 `SLH_DESKTOP_ALLOWLIST`，显式 hwnd+精确唯一 UIA 元素 Invoke 或 ValuePattern.SetValue，先逐次批准、拒绝/无 surface 零动作，value 脱敏、20s isolate/COM 清理，仅 Windows；标准 Win32 探针真实验证）；B 落地，完整 CUA/其他平台待续 |
| C5 长任务/工程深化 | **C5a–C5d + LH-2…LH-253 完成（2026-12-21）；LH-215 Vue/GraphQL 调查未接入** | working_set/restore_file/动态上下文、真实本地 Qwen、CLI、checkpoint；Dart LSP 全套诊断/导航/补全/重命名/格式化/actions/hover，worktree 隔离、批量编辑、补丁；LH-22–LH-25 把代码智能工具逐步多语言化（写工具保留 read-before-edit/hash/原子回滚）；LH-26 以真实 pyright/TS5/rust-analyzer 补齐 Python/TS/Rust presets 并修复 URI/capability/quiescence/进程树兼容；LH-27 支持可信 server `settings` 与自定义 `wait_for_server_status`；LH-28 workspace symbols 自动 manifest 语言/seed；LH-29 非 Dart diagnostics 目录/工作区扫描（单 server、≤20 文件 fail-closed）；LH-30 多文件诊断复用单 server 会话；LH-31 all_languages 单调用多 server 分组与共享预算；LH-32 run_check 内置测试结构化摘要；LH-33 Node/Jest/Vitest 测试摘要；LH-34 run_check 内置测试 test_filter；LH-35 project_checks 增加 .NET/Maven/Gradle 发现；LH-36 dotnet test 中英文 xUnit 摘要；LH-37 dotnet/maven/gradle test_filter；LH-38 Node/Jest/Vitest test_filter；LH-39 run_check 每 attempt 证据；LH-40 Maven/Gradle 真实验证；LH-41 Maven/Gradle 结构化测试摘要；LH-42 CTest 发现与 test_filter；LH-43 CTest 结构化测试摘要；LH-44 code_implementation；LH-45 code_type_definition；LH-46 code_signature_help；LH-47 只读 browser_screenshot；LH-48 code_call_hierarchy；LH-49 code_document_highlights；LH-50 跨 server LSP 真实验证；LH-51 只读 git_log；LH-52 只读 git_show；LH-53 只读 git_blame；LH-54 browser_screenshot full_page；LH-55 code_call_hierarchy max_depth；LH-56 git_diff stat_only；LH-57 code_type_hierarchy；LH-58 browser_screenshot selector；LH-59 只读 git_branch_list；LH-60 selector 非法 CSS 诊断；LH-61 code_selection_range；LH-62 code_folding_range；LH-63 git_diff rev；LH-64 git_branch_list remotes/detached HEAD；LH-65 git_tag_list；LH-66 code_inlay_hints；LH-67 git_diff name_only；LH-68 git_merge_base；LH-69 git_log author/grep；LH-70 git_log since/until；LH-71 git_diff ignore_whitespace；LH-72 git_show name_only/ignore_whitespace；LH-73 多模态截图输入（MessageImage/read_image/browser_screenshot 图像工具结果/CLI --image，本地 Qwen 视觉13/13+工具循环实测）；LH-74 多模态 UI（composer 选择/预览/移除、图片-only、气泡显示、历史复用、vision profile gating、CLI 交互 /image）；LH-75 任意语言可信项目检查注册表（SLH_PROJECT_CHECKS）；LH-76 只读 LSP 文档链接与代码透镜（code_document_links / code_lenses）；LH-77 WorkspaceEdit resource operations 只读报告/apply 写前整体拒绝；LH-78 自定义检查 test_filter_template 安全筛选；LH-79 LSP server `manifest_files` 自动语言选择；LH-80 `code_actions` 只读 `codeAction/resolve` 补齐；LH-81 `code_document_links` 只读 `documentLink/resolve` 补齐；LH-83 `code_completion` 只读 `completionItem/resolve` 文档/额外编辑计数；LH-84 只读 LCOV `coverage_summary`；LH-85 `coverage_summary` 支持 Go coverprofile；LH-86 `coverage_summary` 支持 coverage.py JSON；LH-87 `coverage_summary` 支持 Istanbul coverage-final.json；LH-88 coverage_summary 兼容 UTF-8 BOM；LH-89 code_workspace_symbols opt-in all_languages 多 server 分组；LH-90 run_check flaky retry evidence 显式标记；LH-91 all_languages 真实 Dart+Go 回归验证；LH-92 coverage_summary 报告大小上限 2→8 MiB；LH-93 coverage_summary 支持 Cobertura XML；LH-94 Cobertura XML 边界/BOM 回归测试；LH-95 逐调用审批 seam + browser_interact 受控浏览器输入；LH-96 desktop_interact Windows UIA 语义输入；LH-97 browser_interact 验收边界/超时测试；LH-98 desktop_interact 敏感/只读/禁用真实控件测试；LH-99 UIA lookup 节点预算真实有界修复；LH-100 browser_interact 输出填值原文/编码变体脱敏；LH-101 同源 URL 查询编码脱敏真实 E2E；LH-102 desktop_interact 最小化窗口 IsIconic 显式拒绝；LH-103 bash 临时脚本并发碰撞修复；LH-104 desktop_interact 批准后最小化竞态真实测试；LH-105 bash 大输出 spill 文件并发碰撞修复；LH-106 run_check evidence 文件名并发防碰撞加固；LH-107 checkpoint id 并发碰撞加固；LH-108 performWin32UiaAction 平台边界最小化保护；LH-109 desktop_interact 批准后窗口标题变化真实测试；LH-110 审批等待中 dispose/cancel 后迟到批准拒绝；LH-111 UI 新会话清理 pending approval；LH-112 审批 handler 清除/替换后迟到批准拒绝；LH-113 新会话 pending approval 无 cancel-token 回归；LH-114 审批结算清理/旧 stream 所有权；LH-115 真实 offscreen UIA 目标审批前拒绝；LH-116 browser_interact URL 长度/控制字符审批边界；LH-117 只读浏览器观察工具 URL 边界一致化；LH-118 desktop_interact 审批显示字段有界化；LH-119 browser_interact 可选审批后截图；LH-120 浏览器观察截断 UTF-16 代理对安全；LH-121 工作区只读工具截断 UTF-16 代理对安全；LH-122 剩余截断路径 UTF-16 代理对安全；LH-123 截断审计收尾（Windows 标题/质量报告 answer）；LH-124 只读浏览器截图 artifact 文件名并发唯一化；LH-125 browser_interact 截图失败/超时临时 artifact 清理；LH-126 截图失败清理 tracker 可测化/确定性测试；LH-127 browser_interact 审批前浏览器可用性预检；LH-128 真实审批截图到下一模型轮 ImageBlock 的 gateway 集成测试；LH-129 domain 审批请求显示字段统一有界/单行校验；LH-130 desktop_interact selector 拒绝全部 ASCII 控制字符；LH-131 browser_interact selector 拒绝全部 ASCII 控制字符；LH-132 工具返回截图在 UI 展开工具结果中展示；LH-133 host-only 工具截图不进入后续出站提示历史的回归测试；LH-134 gateway 解析 host-only 工具图像避免重复整图复制；LH-135 浏览器只读/受控截图统一正尺寸与≤16384px 边界；LH-136 截图校验完整 PNG signature/IHDR chunk header；LH-137 浏览器截图校验 IHDR chunk CRC32；LH-138 只读 browser_screenshot selector 统一拒绝全部 ASCII 控制字符；LH-139 Windows desktop_interact 新增审批后 UIA TogglePattern.Toggle；LH-140 Windows desktop_interact 新增审批后 SelectionItemPattern.Select；LH-141 并行负载下时序敏感测试稳定化；LH-142 Windows desktop_interact 新增 ExpandCollapsePattern Expand/Collapse；LH-143 Windows desktop_interact 新增多选 AddToSelection/RemoveFromSelection；LH-144 Windows 只读 desktop_screenshot 真实窗口截图；LH-145 desktop_screenshot 真实窗口像素内容解码回归；LH-146 desktop_screenshot 最小化/失效 hwnd 拒绝与无 artifact 残留测试；LH-147 desktop_screenshot 有符号 RECT 支持负位置窗口；LH-149 desktop_screenshot 四并发 artifact 唯一性回归；LH-150 Windows desktop_send_key 审批后 Enter/Tab/Escape 单键输入；LH-151 Windows desktop_click 审批后客户端左键点击；LH-152 Windows desktop_type_text 审批后 WM_CHAR 有界脱敏文本输入；LH-153 desktop_click 支持 left/right/middle 单次点击；LH-154 Windows desktop_drag 审批后客户端左键拖动；LH-155 Windows desktop_scroll 审批后单格 up/down 滚轮消息；LH-156 desktop_send_key 扩展有界编辑/导航键；LH-157 desktop_click 可选 left double_click；LH-158 CLI raw desktop工具gate零暴露回归；LH-159 desktop_scroll 横向 left/right 滚轮消息；LH-160 Windows探针teardown进程树清理加固；LH-161 project_checks测试临时目录/后台job teardown加固；LH-162 后台job有界等待/真实LSP目录teardown稳定性加固；LH-163 browser_interact 新增 double_click(selector)；LH-164 browser_interact press 扩展编辑/导航键；LH-165 browser_interact 新增 scroll_down/up(selector)；LH-166 browser_interact fill 空字符串清除可编辑字段；LH-167 code_navigation真实LSP fixture清理重试；LH-168 observation/preset真实测试清理窗口加固；LH-169 desktop_send_key 增加 Space；LH-170 browser_interact press 增加 Space；LH-171 browser_interact press 增加 PageUp/PageDown；LH-172 browser_interact 新增横向 scroll_left/right(selector)；LH-173 desktop_send_key 增加 PageUp/PageDown/Insert；LH-174 browser_interact 新增 right_click(selector)；LH-175 browser_interact 新增 hover(selector)；LH-176 browser_interact 新增 drag(selector,to_selector)；LH-177 JSON/CSS/HTML、LH-178 C#、LH-180 YAML、LH-181 Bash、LH-183 PHP真实语言服务器预设；LH-185/186 decoder、LH-187 manifest audit、LH-188–191 trace metadata model/codecs、LH-192 read-only reader、LH-193 writer、LH-194 opt-in metadata gateway observer；LH-195 app trace capture wiring；LH-196 bounded recorder retention；LH-197真实loopback trace E2E测试；LH-198只读trace元数据回放CLI；LH-199聊天CLI显式trace capture接线；LH-200捕获创建前导出目标预检；LH-201代码模式CLI显式opt-in滚动摘要压缩；LH-202代码工具统一实时R4输出截断与CLI opt-in；LH-203 adapters测试并发稳定配置；LH-204 CLI预算校验提前受控退出64；LH-205 trace旁路记录真实压缩决策；LH-206 CLI显式SLH_PROFILE配置解析；LH-207 CLI profile开关显式env/flag覆盖；LH-208真实gopls测试合理60s超时预算；LH-209 CLI legacy预算/系统提示env补齐；LH-210 Dockerfile/Containerfile可信LSP预设与basename路由；LH-211可信自定义SLH_LSP_SERVERS file_names；LH-212 CLI legacy SLH_PROVIDER env；LH-213 Prisma内置LSP预设；LH-214 Svelte内置LSP预设；LH-215 Vue/GraphQL调查未接入；LH-216 CLI显式--profile flag；LH-217 Vimscript内置LSP预设；LH-218 run_check可选JUnit XML报告摘要；LH-219 JaCoCo XML coverage_summary；LH-220真实UIA测试10s异步树预算；LH-221 coverage XML真实根元素路由；LH-222 Clover XML coverage_summary；LH-223 JUnit XML边界回归；LH-224 coverage XML BOM/max_files边界回归；LH-225 真实JaCoCo报告验证/fixture回归；LH-226 CLI --list-profiles；LH-227 slh_trace --summary-only；LH-228 CLI --version；LH-229 slh_trace --json聚合摘要；LH-230 TOML内置preset；LH-231 list-profiles --json；LH-234 Bash缺shellcheck诊断fail-closed；XML/Solidity调查未接入；Windows-first其余已确认长任务待做 |
| C6 可选插件 | 未开始/候选 | MCP/ACP/后台/长期记忆/轨迹等逐个确认；默认关闭；无假 UI |

每阶段范围/非目标/验收/退出条件以 roadmap 为准；**LH-1–LH-6 长程批次已完成**，下一门为受控输入 ADR/确认。调研参考
见 [四家开源 Harness 报告](docs/references/open-source-harness-prompt-and-code-system-research.md)
（876 行，Qwen Code / DeepSeek Harness / OpenCode / Flutter Agent Harness 固定 commit，
机制对照 + SLH prompt 分层 + code 工具/统一 bash/测试/PC 自动化建议）。

## 核心原则速览

- **R1** 每个 prompt 改动回答：新增 token 换来什么具体行为？成本/验证/回滚？
- **R2** 每轮请求前查预算；策略可开关/阈值可配；未知显示 unknown，不伪造节省。
- **R3** 同会话稳定 system prefix 逐字节不变；动态事实尾部/独立 user snapshot。
- **R4** 工具输出有界、头尾保留、保守清洗、明确截断标记/spill。
- **R5** 默认单 agent；多 agent/子代理只按确认的边界与预算（本地默认关闭）。
- **R6** 压缩保留路径/参数/错误/格式/用户原话等承重信息，不被删改。
- 安全/权限/正确性/真实证据优先级最高；不绕过 deny、不伪造绿色、不泄露 secret。
- 先窄闭环、实测后扩张；一阶段一确认；不建空壳/假开关/默认常驻插件。
- 三 PC 统一 bash（Windows 必装 MSYS2/Git Bash，缺则明确失败与修复）；未实测平台
  如实标注。完整方法/反模式/checklist 见 [methodology.md](docs/methodology.md)。

## 目录与开发规范

```text
apps/slh_app/        Flutter 可执行应用 + composition root + 本地设置/DPAPI
packages/
  slh_domain/        纯 Dart 领域模型、上下文/预算/capability 骨架
  slh_contracts/     三个防火墙接口
  slh_adapters/      agentic_harness 适配 + OpenAI Responses/Anthropic gateways
  slh_ui/            主题、响应式 UI、设置、Markdown/高亮、多语言字体
docs/                宪法、方法论、路线、架构、UI、质量、配置、ADR、调研
tool/                架构检查、质量 runner/reports、语料等
```

命名/目录规范见 [conventions.md](docs/conventions.md)：`slh_` 前缀 `snake_case`；
`UpperCamelCase` 类型；每个包只 `lib/<package>.dart` 公共入口，细则在 `lib/src/`；
按领域概念建目录，不建万能 utils/common；不复制 vendor 类型。

## 文档地图（精选）

| 文档 | 读者 | 内容 |
| --- | --- | --- |
| [AGENTS.md](AGENTS.md) | 编码代理 / 贡献者 | 当前阶段与确认门、硬边界、命令、workflow、prompt/UI 规则、Git 授权、完成定义 |
| [docs/design-principles.md](docs/design-principles.md) | 所有人 | 工程宪法：总宗旨/优先级/当前 code 目标、R1–R6、防火墙、UI/token 事实、工程纪律 |
| [docs/methodology.md](docs/methodology.md) | 所有人 | 哲学→原则→方法：证据等级、提示/工具/安全/测试/设计/UI 方法、反模式、验收 checklist |
| [docs/roadmap.md](docs/roadmap.md) | 所有人 | **唯一路线真源**：已完成基线、Stage C0–C6、每阶段范围与退出条件、待确认项 |
| [docs/requirements-baseline.md](docs/requirements-baseline.md) | 所有人 | 当前需求总账：目标、已实现事实、第一阶段模型、未来候选、开放决定 |
| [docs/architecture.md](docs/architecture.md) | 开发者 / 评审 | 分层职责、导入规则、当前目录、P2/P4 实施边界、未来扩展 |
| [docs/target-architecture.md](docs/target-architecture.md) | 架构 / 评审 | 薄内核+可插拔外环、profile/prompt/budget/capability 目标设计 |
| [docs/ui-design.md](docs/ui-design.md) | 设计 / 前端 / 评审 | Prism/Lightfield、Iris/Midnight Iris、布局、组件、动效、验收历史 |
| [docs/conventions.md](docs/conventions.md) | 开发者 | 命名/目录/Riverpod/依赖/文档/测试/字体/许可证规范 |
| [docs/quality.md](docs/quality.md) | 开发者 / 评审 | 检查命令、分层验证、质量门槛、真实模型/本地/持久化证据与限制 |
| [docs/config/README.md](docs/config/README.md) | 维护者 / 测试 | 模型配置卡、秘密边界、SLH_PROFILE、UI 配置/持久化说明 |
| [docs/config/ab-testing.md](docs/config/ab-testing.md) | 测试 / 评审 | A/B 四 arm 协议、gate、报告命名 |
| [docs/reference-foundations.md](docs/reference-foundations.md) | 所有人 | `agentic_harness` 运行时依赖与外部参考地基、快照/许可/边界 |
| [docs/references/flutter-agent-harness.md](docs/references/flutter-agent-harness.md) | 维护者 / 评审 | IstiN/flutter_agent_harness 专题阅读笔记（prompt 资产/双通道压缩/来源安全） |
| [docs/references/open-source-harness-prompt-and-code-system-research.md](docs/references/open-source-harness-prompt-and-code-system-research.md) | 设计 / 评审 | 四家开源 Harness 提示词与代码系统调研（固定 commit、机制对照、SLH 设计、bash/自动化路线） |
| [docs/tasks/pluggable-capabilities.md](docs/tasks/pluggable-capabilities.md) | 维护者 / 评审 | MCP/ACP/多 agent/后台/长期 memory/轨迹候选：默认关闭/预算/安全/排期 |
| [docs/tasks/model-capability-profiles.md](docs/tasks/model-capability-profiles.md) | 维护者 / 评审 | 两模型能力档案/分档提示/A-B 任务分析 |
| [ADR 0001](docs/decisions/0001-agentic-harness-distribution.md) ~ [ADR 0008](docs/decisions/0008-language-server-registry.md) | 维护者 | vendor 分发、异步压缩、provider 范围、云端 subagent、私有 LAN opt-in、本地设置/DPAPI、adapters 窄 FFI/Job Object、可信多语言 LSP 注册表 |
| [docs/third-party-notices.md](docs/third-party-notices.md) | 维护者 | agentic_harness/highlight_fork/flutter_markdown_plus/markdown/ffi/win32 与随包字体的许可全文 |
| [docs/roadmap.md](docs/roadmap.md) | 所有人 | Stage C0–C6、阶段门、下一步 |

历史质量/实现细节与完整证据保存在 [docs/quality.md](docs/quality.md) 和历史 commit；
旧的分散任务记录仍在 docs/config、docs/tasks、docs/design 等目录，以当前权威文档为准。

## 参与方式与 Git

1. 先读 [AGENTS.md](AGENTS.md)、[design-principles.md](docs/design-principles.md)、
   当前 [roadmap.md](docs/roadmap.md)、[methodology.md](docs/methodology.md)。
2. 只做当前已获确认的阶段；每阶段先最小切片、测试、证据、文档、审阅；不确定/冲突先问。
3. 夜间自动授权（用户 2026-12-20）允许验证通过的里程碑**本地 commit**；
   **push/tag 必须等用户逐次明确指令**，即使此前允许过推送；旧 tag 不移动、不改写历史。
4. 真实 endpoint/密钥永不入库/日志/报告/截图；不运行参考仓库代码或复制大段提示词。

## 许可证

原创代码与文档采用 **GNU General Public License v3.0 only（GPL-3.0-only）**，完整
文本见 [LICENSE](LICENSE)。第三方组件/字体仍适用各自原许可证、不重许可为 GPL：
`agentic_harness 2.2.0`、`highlight_fork 1.1.0`（MIT）；`flutter_markdown_plus 1.1.0`、
`markdown 7.4.0`、`ffi 2.2.0`、`win32 6.4.0`（BSD-3-Clause）；Noto Sans/SC/TC/JP/KR
与 JetBrains Mono（SIL OFL 1.1）。完整版权/许可全文见
[third-party-notices.md](docs/third-party-notices.md)，字体许可在
`packages/slh_ui/assets/fonts/OFL-*.txt`。应用图标、组织标识与发布渠道尚未定案。
