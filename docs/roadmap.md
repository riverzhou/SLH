# SLH 开发路线图与确认门

> **Windows-first v1 可用版（内部）收尾完成（2026-12-22）**：多工作区/最近列表、
> 纯聊天与工作区独立会话持久化、输入区工作区/权限入口已落地；541测试ALL_PASS，
> 真实重启/切换验收通过（LH-293）。三类简单插件均实现：工作流Skill包；本地 stdio
> MCP 工具插件（真实 Chrome Browser MCP `tab list` 验证）；项目验证检查插件
> （固定argv/逐调用审批/有界执行；非系统沙箱）。会话级审批仅内存、换会话/重启失效；
> 工作区可新建空文件夹；图片上限10张/缩略图。最新全量门551测试通过；
> 详见 [v1 可用版验收记录](releases/v1.0-usable-acceptance.md)；仍非对外发布包或全平台支持。

> 更新时间：2026-12-20  
> 当前阶段：**C1/C2/C3、C4 只读观察（DOM/窗口枚举/UIA AX 树/浏览器错误诊断/无障碍树/只读截图）、C5a 工作台最小切片、C5b 真实本地 Qwen 代码任务端到端验证、C5c 纯 Dart CLI code-mode、C5d 持久化 checkpoint/restore、LH-2.1 working_set 动态上下文（opt-in）、LH-2.2 checkpoint_delete、LH-3 bash 超时进程树收尾、LH-4 去 PowerShell（Dart FFI Job Object）与 LH-5 清空剩余 PowerShell 调用（Dart FFI 窗口/UIA）、LH-6 超时转后台 handoff（bash_job）、LH-7 Dart 真实诊断与文件版本（code_diagnostics）、LH-8 Dart LSP 符号大纲（code_symbols）、LH-9 Dart LSP 定义/引用导航（code_definition / code_references）、LH-10 Dart LSP 补全与重命名预览（code_completion / code_rename_preview）、LH-11 受控应用 Dart LSP 重命名（code_rename_apply）、LH-12 Dart LSP 工作区符号搜索（code_workspace_symbols）、LH-13 Dart LSP 格式化（code_format）、LH-14 Dart LSP Code Actions 只读预览（code_actions）、LH-15 工作区隔离 Git Worktree（worktree_list/create/remove）、LH-16 worktree 内项目检查（project_checks/run_check workdir）、LH-17 worktree 内 Git 状态与差异（git_status/git_diff workdir）、LH-18 原子批量精确编辑（apply_edits）、LH-19 Unified Diff 补丁应用（apply_patch）、LH-20 apply_patch 兼容性增强（no-newline/CRLF/新建/删除）、LH-21 Dart LSP Hover 悬停信息（code_hover）、LH-22 多语言只读 LSP 导航（code_symbols / code_definition / code_references / code_hover；Dart/Go/C/C++ 实测、可信 `SLH_LSP_SERVERS` 注册表）、LH-23 多语言补全与工作区符号（code_completion / code_workspace_symbols）、LH-24 多语言诊断与 Code Actions（code_diagnostics 非 Dart 显式文件 / code_actions）、LH-25 多语言格式化与受控重命名（code_format / code_rename_preview / code_rename_apply）、LH-26 真实多语言 server 验证与协议兼容加固（pyright/TS5/rust-analyzer；URI/capability/quiescence/进程树）、LH-27 任意语言 LSP 的 settings 与 readiness 配置（workspace/configuration、自定义 wait_for_server_status）、LH-28 工作区符号自动语言选择（manifest→server、自动 seed）、LH-29 非 Dart 诊断的目录/工作区扫描（单 server、≤20文件）、LH-30 单 server 会话批量诊断（一次 initialize/逐文件 didOpen）、LH-31 单调用多 server 诊断分组（opt-in all_languages/共享预算）、LH-32 run_check 结构化测试失败摘要（Dart/pytest/Go/Cargo）、LH-33 Node/JS 测试器结构化摘要（Node test/Jest/Vitest）、LH-34 run_check 目标测试筛选（test_filter/安全 argv）、LH-35 project_checks 更多生态（.NET/Maven/Gradle）、LH-36 dotnet test 结构化摘要（英文/中文 xUnit）、LH-37 .NET/Maven/Gradle test_filter、LH-38 Node/Jest/Vitest test_filter（npm/pnpm）、LH-39 run_check 每 attempt 日志/摘要证据、LH-40 Maven/Gradle 真实验证（ignored .local）、LH-41 Maven/Gradle 结构化测试摘要、LH-42 CMake/CTest 发现与 test_filter、LH-43 CTest 结构化测试摘要、LH-44 code_implementation 只读实现定位、LH-45 code_type_definition 类型定义导航、LH-46 code_signature_help 签名帮助、LH-47 只读 browser_screenshot、LH-48 code_call_hierarchy 调用层级、LH-49 code_document_highlights 局部符号高亮、LH-50 跨 server LSP 真实验证、LH-51 只读 git_log、LH-52 只读 git_show、LH-53 只读 git_blame、LH-54 browser_screenshot full_page、LH-55 code_call_hierarchy max_depth、LH-56 git_diff stat_only、LH-57 code_type_hierarchy 类型层级、LH-58 browser_screenshot selector、LH-59 只读 git_branch_list、LH-60 selector 非法 CSS 诊断、LH-61 code_selection_range 语法选择范围、LH-62 code_folding_range 代码折叠范围、LH-63 git_diff rev 比较、LH-64 git_branch_list remotes/detached HEAD、LH-65 只读 git_tag_list、LH-66 code_inlay_hints 内联提示、LH-67 git_diff name_only、LH-68 只读 git_merge_base、LH-69 git_log author/grep 过滤、LH-70 git_log since/until 日期过滤、LH-71 git_diff ignore_whitespace、LH-72 git_show name_only/ignore_whitespace、LH-73 多模态截图输入（本地 Qwen 视觉实测）、LH-74 多模态 UI/能力补齐、LH-75 任意语言可信项目检查注册表（SLH_PROJECT_CHECKS）、LH-76 只读 LSP 文档链接与代码透镜（code_document_links / code_lenses）、LH-77 LSP WorkspaceEdit resource operations 写前拒绝（只读预览/fail-closed）、LH-78 自定义检查安全测试筛选模板（test_filter_template）、LH-79 可信 LSP server 的 manifest_files 自动选择、LH-80 code_actions 只读 codeAction/resolve、LH-81 code_document_links 只读 documentLink/resolve、LH-83 code_completion 只读 completionItem/resolve、LH-84 只读 LCOV coverage_summary、LH-85 Go coverprofile coverage_summary、LH-86 Python coverage.py JSON coverage_summary、LH-87 Istanbul coverage-final.json coverage_summary、LH-88 coverage_summary UTF-8 BOM 修复、LH-89 code_workspace_symbols opt-in all_languages、LH-90 run_check flaky retry evidence、LH-91 all_languages 真实 Dart+Go 验证、LH-92 coverage_summary 报告上限提高到 8 MiB、LH-93 coverage_summary 支持 Cobertura XML、LH-94 Cobertura XML 边界/BOM 回归测试、LH-95 逐调用审批 seam + browser_interact（受控浏览器输入切片 A）、LH-96 desktop_interact（Windows UIA 切片 B）、LH-97 browser_interact 验收边界测试、LH-98 desktop_interact 敏感/只读/禁用控件真实测试、LH-99 UIA lookup 节点预算真实有界修复、LH-100 browser_interact 最终输出填值脱敏、LH-101 同源查询编码脱敏真实 E2E、LH-102 desktop_interact 最小化窗口显式拒绝、LH-103 bash 临时脚本并发碰撞修复、LH-104 desktop_interact 批准后最小化竞态真实测试、LH-105 bash 大输出 spill 文件并发碰撞修复、LH-106 run_check evidence 文件名并发防碰撞加固、LH-107 checkpoint id 并发碰撞加固、LH-108 performWin32UiaAction 平台边界最小化保护、LH-109 desktop_interact 批准后窗口标题变化真实测试、LH-110 审批等待中 dispose/cancel 后迟到批准拒绝、LH-111 UI 新会话清理 pending approval、LH-112 审批 handler 清除/替换后迟到批准拒绝、LH-113 新会话 pending approval 无 cancel-token 回归、LH-114 审批结算清理/旧 stream 所有权、LH-115 真实 offscreen UIA 目标审批前拒绝、LH-116 browser_interact URL 长度/控制字符审批边界、LH-117 只读浏览器观察工具 URL 边界一致化、LH-118 desktop_interact 审批显示字段有界化、LH-119 browser_interact 可选审批后截图、LH-120 浏览器观察截断 UTF-16 代理对安全、LH-121 工作区只读工具截断 UTF-16 代理对安全、LH-122 剩余截断路径 UTF-16 代理对安全、LH-123 截断审计收尾（Windows 标题/质量报告 answer）、LH-124 只读浏览器截图 artifact 文件名并发唯一化、LH-125 browser_interact 截图失败/超时临时 artifact 清理、LH-126 截图失败清理 tracker 可测化/确定性测试、LH-127 browser_interact 审批前浏览器可用性预检、LH-128 真实审批截图到下一模型轮 ImageBlock 的 gateway 集成测试、LH-129 domain 审批请求显示字段统一有界/单行校验、LH-130 desktop_interact selector 拒绝全部 ASCII 控制字符、LH-131 browser_interact selector 拒绝全部 ASCII 控制字符、LH-132 工具返回截图在 UI 展开工具结果中展示、LH-133 host-only 工具截图不进入后续出站提示历史的回归测试、LH-134 gateway 解析 host-only 工具图像避免重复整图复制、LH-135 浏览器只读/受控截图统一正尺寸与≤16384px 边界、LH-136 截图校验完整 PNG signature/IHDR chunk header、LH-137 浏览器截图校验 IHDR chunk CRC32、LH-138 只读 browser_screenshot selector 统一拒绝全部 ASCII 控制字符、LH-139 Windows desktop_interact 新增审批后 UIA TogglePattern.Toggle、LH-140 Windows desktop_interact 新增审批后 SelectionItemPattern.Select、LH-141 并行负载下时序敏感测试稳定化、LH-142 Windows desktop_interact 新增 ExpandCollapsePattern Expand/Collapse、LH-143 Windows desktop_interact 新增多选 AddToSelection/RemoveFromSelection、LH-144 Windows 只读 desktop_screenshot 真实窗口截图、LH-145 desktop_screenshot 真实窗口像素内容解码回归、LH-146 desktop_screenshot 最小化/失效 hwnd 拒绝与无 artifact 残留测试、LH-147 desktop_screenshot 有符号 RECT 支持负位置窗口、LH-149 desktop_screenshot 四并发 artifact 唯一性回归、LH-150 Windows desktop_send_key 审批后 Enter/Tab/Escape 单键输入、LH-151 Windows desktop_click 审批后客户端左键点击、LH-152 Windows desktop_type_text 审批后 WM_CHAR 有界脱敏文本输入、LH-153 desktop_click left/right/middle 单次点击、LH-154 desktop_drag 客户端左键拖动、LH-155 desktop_scroll 单格 up/down 滚轮消息、LH-156 desktop_send_key 扩展有界编辑/导航键、LH-157 desktop_click 可选 left double_click、LH-158 CLI raw desktop工具gate回归、LH-159 desktop_scroll 横向 left/right 滚轮消息、LH-160 Windows探针teardown进程树清理加固、LH-161 project_checks测试teardown加固、LH-162 后台job等待/LSP目录teardown稳定性加固、LH-163 browser_interact double_click新增、LH-164 browser_interact press编辑/导航键扩展、LH-165 browser_interact scroll_down/up新增、LH-166 fill空字符串清除、LH-167 code_navigation真实LSP fixture清理重试、LH-168 observation/preset清理窗口加固、LH-169 desktop_send_key Space新增、LH-170 browser_interact press Space、LH-171 PageUp/PageDown、LH-172 browser_interact横向scroll_left/right、LH-173 desktop PageUp/PageDown/Insert、LH-174 browser_interact right_click、LH-175 hover、LH-176 browser drag、LH-177 JSON/CSS/HTML真实LSP presets、LH-178 C# csharp-ls、LH-180 YAML yaml-language-server、LH-181 Bash bash-language-server、LH-183 PHP Intelephense preset、LH-185/186 C6纯domain manifest Map/受限JSON decoder、LH-187只读审计工具、LH-188–191 trace元数据纯domain模型/codecs、LH-192只读reader、LH-193 writer、LH-194 observer、LH-195 app trace capture wiring、LH-196 bounded recorder retention、LH-197真实loopback trace E2E测试、LH-198只读trace元数据回放CLI、LH-199聊天CLI显式trace capture接线、LH-200捕获创建前导出目标预检、LH-201代码模式CLI显式opt-in滚动摘要压缩、LH-202代码工具统一实时R4输出截断、LH-203 adapters真实工具测试并发稳定配置、LH-204 CLI预算校验提前与受控退出、LH-205 trace旁路记录真实压缩决策、LH-206 CLI显式SLH_PROFILE配置解析、LH-207 CLI profile开关显式env/flag覆盖、LH-208真实gopls测试合理60s超时预算、LH-209 CLI legacy预算/系统提示env补齐、LH-210 Dockerfile/Containerfile可信LSP预设与basename路由、LH-211可信自定义SLH_LSP_SERVERS file_names、LH-212 CLI legacy SLH_PROVIDER env、LH-213 Prisma内置LSP预设、LH-214 Svelte内置LSP预设、LH-215 Vue/GraphQL LSP调查（未接入）、LH-216 CLI显式--profile flag、LH-217 Vimscript内置LSP预设、LH-218 run_check JUnit XML报告摘要、LH-219 JaCoCo XML coverage_summary、LH-220真实UIA测试异步树等待预算、LH-221 coverage XML真实根元素路由、LH-222 coverage_summary只读Clover XML、LH-223 run_check JUnit XML边界回归、LH-224 JaCoCo/Clover BOM与max_files边界回归、LH-225真实JaCoCo 0.8.13报告验证、LH-226 slh_chat --list-profiles只读目录、LH-227 slh_trace --summary-only只读摘要、LH-228 slh_chat/slh_trace --version、LH-229 slh_trace --json聚合摘要、LH-230 TOML内置preset（真实taplo验证）、LH-231 slh_chat --list-profiles --json完成（LH-232 LuaLS 3.19.4 调查未接入，见 quality §4.323；LH-233 Bash/Shell preset 的 shellcheck 诊断验证与安装提示、LH-234 Bash 诊断缺 shellcheck 时 fail-closed、LH-236 近期文档一致性审计、LH-237 all_languages guard回归、LH-238 LuaLS干净文件诊断后续调查（仍不接入；LH-239合法settings探针仍超时）、LH-240 HEAD全量门快照、LH-241 slh_chat --model-profiles显式资产路径、LH-243 真实pytest 9.1.1 JUnit fixture验证、LH-246 --model-profiles 真实loopback profile请求E2E，见 §4.324–§4.336）；C4 输入已确认 C（AB 均落地）；LSP resource operations/更高级长任务与子代理待继续**（用户已总体批准本次编程助手长程目标）。
> 本页是阶段顺序、范围与验收门的**唯一路线真源**。架构细节见
> [target-architecture.md](target-architecture.md)，工程宪法见
> [design-principles.md](design-principles.md)，工作方法见 [methodology.md](methodology.md)，
> 调研证据见
> [open-source-harness-prompt-and-code-system-research.md](references/open-source-harness-prompt-and-code-system-research.md)。

## 0. 路线总图

SLH 的目标不是做“又一个聊天 UI”，而是做**本地优先、透明、可验证、两个模型可对照的
编程开发 Harness**。路线由两条历史成果线汇合到一条新的主线：

```text
Stage A  文本 Harness 地基（已完成）
  分层骨架 → 三接口/领域 → provider gateway/CLI → 流式 UI → 上下文策略/仪表盘
  两个模型：云端 DeepSeek V4.1 Flash / 本地 Qwen4-35B-A3B（Strata）
  模型档案/提示资产/能力预算骨架、Markdown/多语言字体、4K 实际截图与质量证据

Stage B  运行时基础（已完成最小版）
  非敏感配置本地持久化 + Windows DPAPI 密钥库 + 设置界面/快速选 profile
  消息时间戳/主题/策略持久化；R1–R6 与质量门保持不变

Stage C  编程开发系统（现在主线）
  C0 调研与设计锁定（本报告/路线/任务卡/ADR）
  C1 只读代码理解 MVP
  C2 受控编辑 + 统一 bash + 项目验证闭环
  C3 自动化测试与证据系统
  C4 浏览器/PC 自动化测试
  C5 长任务与工程深化（LSP、worktree、working set、子代理）
  C6 可选插件能力（各自单独确认）

Stage D  跨平台发布与长期演进（始终进行的横向工作，不单独抢跑）
  六平台真机/构建矩阵、恢复与迁移、发布工程、长期语料与质量账本
```

**顺序原则**：一次只推进一个已确认的阶段；横向工作只做与该阶段验收直接相关的最小部分。
不因参考资料里存在某功能就提前引入依赖、假 UI 或常驻提示。

## 1. 北极星与阶段性成功

**总宗旨（不可动摇）**：效率、效能、快速、节省。效能/正确性/安全是硬底线，不能用
token 或速度换质量；每个新增常驻成本都要回答 R1（换来什么行为）和 R2（预算/开关）。

**当前阶段性目标**：把 SLH 做成一个**能可靠完成真实代码任务的编程开发系统**，第一套
完整闭环限定为：

1. 在真实仓库里只读理解代码、项目约定与测试入口；
2. 精准修改代码并解释/展示 diff；
3. 通过统一的 bash 运行真实项目检查，诚实读取退出码与失败；
4. 用自动化测试/回归证据验证，失败可诊断、可取消、可回滚；
5. 通过受控的浏览器/桌面自动化验证真实用户界面（逐步开放，不跳过审批）；
6. 对该过程有 token/时间/工具调用/失败的可观测数据，能针对两个目标模型做 A/B 改进。

**不是当前目标**：另一个模型 provider、训练/推理引擎、默认多 agent、默认后台常驻、
MCP/ACP/插件市场、默认长期记忆、Web 支持、无审批的全自动桌面控制。

## 2. 已完成基线（后续不可无意破坏）

| 基线 | 状态 | 关键证据/说明 |
| --- | --- | --- |
| Flutter 六目标壳 + 分层 + 严格导入防火墙 | 已落地 | domain/contracts/adapters/UI/app；架构检查；Windows Release 构建；其他平台未实测不得声称 |
| 三个契约接口 + token/budget/usage/CancelToken/ModelEvent | 已落地 | prompt assembler / context manager / model gateway；纯 Dart 测试 |
| OpenAI Responses + Anthropic Messages gateway；本地 Strata 走 OpenAI Responses | 已落地 | 私有 LAN HTTP 显式 opt-in；密钥不落盘/日志 |
| 高密度三栏/窄屏 UI、双主题、流式文本、usage/速度、折叠思考/工具 | 已落地 | 真实 provider 截图；DSH 参考复核；消息时间戳 |
| 滚动摘要 + 工具截断 + 预算仪表盘 + 策略设置 | 已落地并经用户确认 | normal-v6/transfer 四 arm gate_met（一次运行/无 seed，统计限制保留）；低层策略默认仍安全关闭 |
| 模型档案/P2 提示资产/capability 预算骨架 | 已落地最小版 | `SLH_PROFILE` 两 profile；`cloud_strong.v1`；manifest/switch/ledger 纯 domain；无真实插件安装 |
| 本地配置持久化 + Windows DPAPI 密钥库 + 设置界面 | 已落地最小版 | 主题/策略/profile/endpoint/密钥；其他平台安全存储尚未适配；会话历史仍只在内存 |
| Markdown GFM/多语言字体/4K 证据 | 已落地 | `flutter_markdown_plus 1.1.0`、Noto/JetBrains OFL、本地 Qwen 截图 |
| 研究与长期参考 | 已落盘 | 四家开源 Harness 提示词/代码系统调研报告（876 行，2026-12-20 快照） |

最近一次全量验证（2026-12-22 LH-289 后）：**534 个测试通过**（domain 95、contracts 2、
adapters 310、UI 48、app 79）、格式 207 文件、`flutter analyze` 无问题、架构 107 文件 0 违规、
Windows Release 构建通过。
未来阶段须保持或超过该基线；基线数字不是最终目标，若减少需明确说明原因与替换证据。

## 3. Stage C — 编程开发系统分阶段计划

### C0. 调研、设计锁定与评测基线（已完成）

**目标**：把“代码开发系统”从愿望变成可执行、可验收、可拒绝的任务。

**产出**：
- 四家参考与外部资料的系统调研报告（已完成）；
- 本路线图、`docs/methodology.md`、相关 ADR/任务卡（本阶段只写文档）；
- `Prompt Pack` 草案（base/code/tools/workspace/compaction；模型风格可替换）；
- 工具 schema 清单/风险等级/审批矩阵/输出预算；
- C1 评测语料与验收定义（多语言仓库、读多写少任务、路径/权限/大输出边界）。

**退出条件**：用户确认 C1 任务卡；无生产代码/依赖被提前改动；权限、安全、预算、失败
语义、用户需确认项写明。**不通过则继续规划，不进 C1。**

### C1. 只读代码理解 MVP（Read-only code copilot）✅ 已完成（2026-12-20）

**实际已交付**：`packages/slh_adapters/lib/src/code/` 的 `SlhAgentTool` 契约与
`createReadOnlyWorkspaceTools`：`read_file`、`list_directory`、`glob`、`grep`、
`git_status`、`git_diff`（canonical path/符号链接检查、忽略目录、行/字节/结果限制、
只读 git、错误结构化）。经 `HarnessModelGateway` 的多步 Runner 实际调用并回传结果；
`code_readonly.v1` 版本化提示资产；AGENTS/QWEN/CLAUDE 层级 loader（项目根→cwd，
内容去重、最大 16KiB、来源路径/digest、快照；通过新建连接/重存工作区刷新）；
`SLH_WORKSPACE`/`SLH_CODE_READONLY` 与 UI 设置对话框的工作区字段（持久 JSON）；
`ChatConnection.codeReadOnlyEnabled` 与页脚“代码只读”提示。**没有写/ shell/测试/
网络/浏览器/桌面工具**。C1 的边界验证、fake-model 多步循环测试、bootstrap 与持久化
测试通过；总测试 129（见 quality §4.17）。

**目标**：模型能在真实仓库中“找到、读到、看对”，还不能改文件或执行命令。

**范围**：
- workspace root/cwd、真实路径 canonicalization、git status/diff（只读）；
- 有界 `read`（行号、分页、字节/单行限制）、`list_directory`、`glob`、`grep`；
- AGENTS/QWEN/CLAUDE 层级 loader：全局→项目→cwd，预算、去重、来源、变更/刷新；
- 版本化 code prompt pack + tool registry/schema；工具不可用时 prompt 与 schema 同步消失；
- 预算账本：prompt/tool schema/每次输出；spill/截断标记；
- 评测：至少 2 种语言仓库、CJK/Unicode/大文件/空结果/路径越界/符号链接。

**范围外**：写文件、shell、网络、测试执行、子代理、记忆/插件、桌面操作。

**C1 实际退出证据**：工具/指令/boundary/多步 fake-model 循环测试通过；`flutter analyze`、
架构 55 文件、Windows Release 构建通过；见 `docs/quality.md` §4.17。未做的部分
（动态热刷新、真实模型 C1 结果、正式权限策略）列入 C2/C3 限制，不冒充已完成。

### C2. 受控编辑 + 统一 bash + 项目验证闭环 ✅ 最小闭环已完成（2026-12-20）

**实际已交付**：`createCodingWorkspaceTools` 在 C1 只读集上增加 `edit_file`（read-before-edit、
旧内容唯一/`replace_all`、文件哈希陈旧检测、UTF-8、旧值≠新值）、`write_file`
（新建安全、已存在必须 fresh read、同目录临时文件原子替换）、`bash`（统一 bash；
Windows 仅 MSYS2/Git for Windows bash.exe，可 `SLH_BASH_PATH` 覆盖；缺失返回
明确修复指引；`--noprofile --norc -c`；显式 cwd；timeout/sigterm/sigkill；stdout/stderr
合并标记；exit code；24000 字符显示上限+临时 spill；非交互无 TTY）。`HarnessModelGateway`
仅对传入 codeTools 显式 allow；`SLH_CODE_MODE=edit` 是用户显式编辑/bash 同意开关并选择
`code_workspace.v1` prompt；默认仍只读，避免静默扩大权限。Edit/bash 仅前台、无逐调用
UI 审批、无显式后台启动/TTL（这些属于后续审批/工程深化，不冒充完成）；Windows 超时
先转后台 job 再决定 wait/kill，见下文 LH-6 补充；工作区写仍只能通过受控 edit/write/bash 的显式模式。

**目标**：首个端到端“代码任务可交付”闭环：改得准、跑得动、结果真实。

**范围**：
- `edit`/`write_file`/`apply_patch`：read-before-edit、oldString exact/唯一、hash/陈旧检测、
  小 diff、可回滚/checkpoint 最小版；
- **统一 bash adapter（三 PC 同语义）**：
  - Windows 必须先有 MSYS2/Git Bash；缺失时明确启动/工具错误与修复指引，不回退 cmd/PowerShell；
  - 非交互 bash、cwd 参数、timeout/cancel/进程树/exit code、stdout/stderr 上限、spill、
    后台 job、环境清洗（NO_COLOR/TERM/PAGER）、路径桥接只在 adapter 边界发生；
  - 在 Windows 实测 Git Bash 路径、引号、CJK、CRLF、Unicode 与 kill tree；macOS/Ubuntu
    使用相同 bash 工具 schema；未测平台不声称通过；
- 权限/审批最小版：action/resource/effect 或等价规则；默认未匹配=ask；
  deny 不可绕过；覆盖 read/edit/shell/web 等；审批 UI/agent 拒绝结果结构化；
- 项目检查发现：从 README/manifest 提取/选择真实命令，不凭模型猜命令；
- 运行真实测试/构建/format/analyze；记录 exit code、耗时、输出 artifact；失败不伪造；
- 事件日志最小版：prompt 版本/工具调用/用时/退出码/压缩/错误可重建；默认本地；
- 会话/预算：持久化设置与 profile 兼容；策略可开关；绝不把未测路径说成可用。

**范围外**：浏览器/桌面 CUA、默认子代理、MCP/ACP、长期记忆、后台常驻 agent。

**C2 最小闭环退出证据**：fake-model 真实 Runner 多步循环（read_file→edit_file→bash→
最终回答）通过，文件实际变为预期；edit 哈希陈旧/未读拒绝、write 新建/覆盖拒绝、
路径逃逸拒绝、bash 成功/失败 exit code/cwd/stderr/spill、Windows 缺 bash 提示、
只读 disabled/显式 edit prompt 选择、workspace 持久恢复均测试通过；`flutter analyze`/
架构 55/Windows Release 构建通过；总测试 132（quality §4.18）。正式逐调用审批/进程树
kill/后台 job/多平台 bash 实测仍未做（Windows 进程树收尾见下文 LH-4 补充），下一阶段继续验证；不把这些未验证能力写成已支持。

**LH-3 补充（2026-12-20，bash 超时进程树收尾）**：`bash`/`run_check` 共用 `_runBash`；
Windows 经一次性 PowerShell Job Object helper（KILL_ON_JOB_CLOSE，自身入 job 后
启动 bash，ready 文件后才开始 timeoutMs）运行命令；超时 kill helper 关闭 job handle
→ OS 终止全部后代（含 cmd.exe/node.exe），等待退出≤2s、管道关闭≤3s；`bash` 状态行
新增 process tree terminated / not confirmed 与 output incomplete 注记；`run_check`
evidence/attempts 新增 `tree_terminated`/`output_complete`。正常退出也清掉后台遗留
后代（前台语义）。无 prompt/tool schema 改动→零新增 token；无新依赖。真实 sleep
超时探针 8.0s→约 1.2s 且无晚到输出；Node/npm hang 超时测试通过；见 quality §4.30。
（其中 PowerShell helper 是 LH-3 的临时实现；LH-4 已按用户选择改为 Dart FFI Job Object，见下。）

**LH-4 补充（2026-12-20，移除 bash/run_check 的 PowerShell helper）**：按用户选择的
方案 A（ADR 0007），adapters 新增唯一 FFI 文件
`packages/slh_adapters/lib/src/platform/win32_job.dart`，用 `dart:ffi`/`package:ffi`
直接调 Win32 Job Object（KILL_ON_JOB_CLOSE、Assign、Terminate、Close）；adapters
增加 `ffi: ^2.2.0` 直接依赖（同版本已在 lock/notices，无新包）。Windows bash 先以
stdin gate 启动（不产生子进程），Dart 将 bash assign 到 job 后写一行放行并 exec
脚本；超时 `TerminateJobObject`，根退出/异常 close job handle 清理所有后代；无
PowerShell helper/EncodedCommand/ready 文件，`run_check` 复用同 runner。checker 新
规则：adapters 只有 `lib/src/platform/` 可导入 dart:ffi/package:ffi，`package:win32`
在 adapters 禁止。prompt/tool schema/预算不变→零新增 token；echo 开销
185–210ms→76–125ms、超时探针 1202ms→1042ms；全量 161 测试（adapters 77）、格式
97 文件、架构 58 文件、analyze/Windows Release 通过；见 quality §4.31。

**LH-5 补充（2026-12-20，清空剩余 PowerShell 调用）**：新增
`packages/slh_adapters/lib/src/platform/win32_desktop.dart`（ADR 0007 窄目录）：
`EnumWindows`/`GetWindowTextW`/`GetWindowThreadProcessId`/`QueryFullProcessImageNameW`
替换 `desktop_list_windows` 的 PowerShell 查询；COM `IUIAutomation`
`get_ControlViewWalker`/`ElementFromHandle` 只读遍历替换 `desktop_accessibility_tree`
的 PowerShell UIA 脚本（字段/上限/Truncated/20s isolate 超时不变；COM 对象全
Release、HRESULT 错误带 0x 码）。observation 测试的 WinForms PowerShell 探针改为
纯 Dart FFI 子进程 fixture（CreateWindowExW 的 STATIC/BUTTON 窗口）。
`observation_tools.dart` 删除 `_axTreeScript`/`_utf16LeBase64`/`powershell.exe` 调用；
仓库审计无可执行 PowerShell 调用（只有“不回退 cmd/PowerShell/WSL”说明与
fixture 注释）。无 prompt/schema 变更→零新增 token；全量 161 测试（adapters 77）、
格式 99 文件、架构 59 文件、analyze/Windows Release 通过；见 quality §4.32。

**LH-6 补充（2026-12-20，超时转后台 handoff）**：用户指出不应到点直接杀。`bash`
超时不再 kill：`_runBash` 保留仍运行的进程/Job Object/输出流并注册为内存后台 job
（`bash_1` 等），返回 job id 与下一步提示；`bash_job`（仅 edit 工具面）
`list/status/wait/kill` 让前台 agent 看状态/耗时/部分输出，`wait_ms` 100–30000
只等待不杀，`kill` 才用 `TerminateJobObject`（回退 direct kill）并确认退出。
最多 8 个 active job、保留 16 条记录；无自动 TTL、不持久化，进程退出由 Job
Object 句柄关闭清理；后台输出持续收集（查询每个 stream 限 5000 字符）。
`run_check` 超时同样转后台：文本 `RUNNING IN BACKGROUND (NOT PASS/FAIL)`，不重试；
证据 `status:'backgrounded'`、`passed:null`、`exit_code:null`、`timed_out:true`、
`background_job_id`、partial logs。工具 schema/描述增加约 1.4k 源码字符（非零
token）；无 prompt 资产/依赖/权限变化。全量 163 测试（adapters 79）、格式 99
文件、架构 59 文件、analyze/Windows Release 通过；见 quality §4.33。

**LH-7 补充（2026-12-20，Dart/Flutter 真实诊断与文件版本）**：C5 Code intelligence
第一个独立小步，不是完整 LSP。edit 工具面新增只读 `code_diagnostics`（readonly
不暴露）：真实 `dart analyze --format machine` → 结构化 ERROR/WARNING/INFO
（`SEVERITY rel:line:col [CODE] message`），`paths`（≤20，默认 workspace 根）/
`min_severity`/`max_items`(1–100)/`timeout_ms`(1000–120000) 全部校验与有界；
每个显示文件附分析时 SHA-256（不改 `_observedHashes`，不写文件）；exit 3 有诊断
仍是正常结果，无诊断且 exit≠0/超时/缺 Dart 明确 error。`resolveDartExecutable`
支持显式 `dartPath`/`SLH_DART_PATH`/当前 dart/Flutter SDK 缓存/PATH；新增可选
`dartPath` 参数便于测试缺 SDK。无新依赖、无 prompt 资产变化；工具 schema 约
+1358 源码字符（非零 token）。真实临时 Dart 包回归 3 个（真实 analyzer、不 mock）：
错误/warning/级别过滤/paths/文件 hash/无 `.dart_tool`/诊断不授予 edit/截断（严格
≤20000 字符）/修好重诊断/越界与非法输入/缺 Dart/慢 analyzer 超时。
全量 166 测试（adapters 82）、格式 100 文件、架构 59 文件、analyze/Windows
Release 通过；见 quality §4.34。后续 LH-8 LSP 符号/定义/引用等另卡确认。

**LH-8 补充（2026-12-20，Dart LSP 符号大纲 code_symbols）**：新增
`packages/slh_adapters/lib/src/code/dart_lsp_client.dart`（纯 Dart）；edit 工具面
只读 `code_symbols`（readonly 不暴露），每次新起 `dart language-server
--protocol=lsp`：Content-Length framing、initialize/initialized/didOpen/
documentSymbol/shutdown/exit、timeout_ms（1000–60000，默认 20000）与 finally kill。
输入 workspace 相对 `.dart` 文件（`_canonicalExisting` containment/symlink 校验）
与 max_items 1–100（默认 50）；返回按 LSP children 递归的分层大纲
（Kind/name/range/selection/detail/container，1-based line:col）、查询时文件
SHA-256、Summary 与 max_items 截断；整段 ≤12000 字符。不写文件/不建
`.dart_tool`/不改 `_observedHashes`；无新依赖、无 prompt 资产变化；工具 schema
约 +1161 源码字符（非零 token）。真实临时 Dart 包 + 真实 language server 回归
（不 mock）：9 个符号（Class/Field/Constructor/Method/Enum/Function/Variable）、
嵌套 container/range/selection、sha256、max_items=1、大文件 12000 字截断、
readonly/edit 暴露、缺/坏路径、缺 Dart、假慢 `.bat` 1000ms 超时 kill、假关闭
server error。全量 169 测试（adapters 85）、格式 102 文件、架构 60 文件、
analyze/Windows Release 通过；见 quality §4.35。后续 definitions/references/
rename/completion 等另卡确认。

**LH-9 补充（2026-12-20，Dart LSP 定义/引用导航）**：`dart_lsp_client.dart` 抽取
共享 `_withDartDocumentConnection`；新增 `DartLspLocation` 解析 LSP Location 与
LocationLink（targetUri/targetRange/targetSelectionRange）；实现
`readDartDefinitions` / `readDartReferences`（initialize 增加 definition.linkSupport
与 references 能力）。edit 工具面新增只读 `code_definition` / `code_references`
（readonly 不暴露）：输入 `path` + 1-based `line`/`column`（验证在文件行与列范围
内）、`max_items` 1–100（默认20）、`timeout_ms` 1000–60000（默认20000），
references 可选 `include_declarations` bool 默认 false。输出 1-based
`- <rel> range=L:C-L:C selection=L:C-L:C`、去重、Summary/max_items 截断、目标
workspace 文件查询时 SHA-256；workspace 外/非 file URI 截断显示并标注
`[outside workspace; not hashed]`；整段严格 ≤12000 字符。不写文件/不建
`.dart_tool`/不改 `_observedHashes`；无新依赖/无 prompt 资产变化；两个 tool
schema 源码块约 1258 + 1366 = 2624 字符（非零 token）。真实临时 Dart 包 + 真实
language server 回归（不 mock，4 测试）：constructor/function/method 定义
（含 range/selection）、空白位置无定义、references 默认排除/include 包含
declaration、max_items=1 截断、两工具越界/坏路径/非 dart/缺 Dart、假慢 `.bat`
1000ms 超时 kill；未 read 的 edit 仍被拒。全量 173 测试（adapters 89）、格式
103 文件、架构 60 文件、analyze/Windows Release 通过；见 quality §4.36。
rename/completion/code actions 仍待后续。

**LH-10 补充（2026-12-20，Dart LSP 补全与重命名预览）**：`dart_lsp_client.dart` 新增
CompletionList/CompletionItem 解析与 `readDartCompletion`（真实 `textDocument/
completion`，先发 documentSymbol 分析 barrier：实测 didOpen 后立即 completion 为
空，barrier 后返回 6 项含 greet/name）、`DartLspTextEdit`/WorkspaceEdit 解析与
`readDartRenamePreview`（真实 `textDocument/rename`）。edit 工具面新增只读
`code_completion` / `code_rename_preview`（readonly 不暴露）：path+1-based
line/column + max_items 1–100（默认 20/50）/timeout_ms 1000–60000（默认
20000）；completion 输出 label/kind/detail/insertText/is_incomplete，rename
预览 new_name（Dart 标识符校验）+ files/ranges/newText + workspace 目标文件
SHA-256 与仅预览不修改提示；空结果/summary/max_items 截断、workspace 外 URI
标注不 hash；≤12000 字符。不写文件/不建 `.dart_tool`/不改 `_observedHashes`；
无新依赖/无 prompt 资产；两 schema 源码块约 1245+1342=2587 字符（非零 token）。
真实临时 Dart 包 + 真实 language server 回归（不 mock，4 测试）：completion
实际 6 items、max_items=1 截断；rename preview 真实 edits at
`range=4:10-4:15` & `range=12:11-12:16 new=welcome`、源文件逐字未变、预览后
未 read 的 edit 仍被拒；坏/越界/缺 Dart、假慢 `.bat` 1000ms 超时 kill。
全量 177 测试（adapters 93）、格式 104 文件、架构 60 文件、analyze/Windows
Release 通过；见 quality §4.37。rename/completion 的写应用仍待后续。

**LH-11 补充（2026-12-20，受控应用 Dart LSP 重命名 code_rename_apply）**：
edit 工具面新增可写 `code_rename_apply`（readOnly=false；readonly 不暴露）：
path+1-based line/column+new_name（Dart 标识符校验）；timeout_ms 1000–60000
（默认20000）。只应用真实 LSP `textDocument/rename` 的 text edits：每个目标
URI 必须 file → `_canonicalExisting` containment/symlink → 普通文件；按 canonical
path/range/newText 去重分组。所有受影响文件必须有 fresh read_file 观察
`_observedHashes` 与当前字节相同（source 另需与 LSP 请求时 hash 相同）；否则
先全部预检 fail-closed 不写任何文件。range 用 `_lspOffsetForPosition`（UTF-16
line/character，CRLF 排除
）验证非重叠后从后往前 apply；no-op 跳过。
写入前 `_originals.putIfAbsent` 保存原字节供 `restore_file`；`_atomicWrite` 每文件，
写后 read-back hash；任一写入/read-back 失败逆序回滚已写文件并如实报错、不更新
`_observedHashes`；全部成功才更新 observed hash 为新 hash。成功输出≤12000字符
（file(s)、text edit 数、每文件 old→new sha256 + read-back verified、restore 提示）。
无新依赖/无 prompt 资产；tool schema 源码块约 1409 字符（非零 token）。
真实临时 Dart 包 + 真实 language server 回归（不 mock，4 测试）：read 后
greet→welcome 改声明+调用、无 `.dart_tool`、更新 observed 后可不重读继续
edit_file；read a.dart/b.dart 后 class WidgetModel→RenamedWidget 改两文件，
`restore_file` 两文件均还原；未 read source/只 read 一半/外部改文件后 stale 都
拒绝且不写；非法 new_name/缺 new_name/line 越界/空白无 edits error；readonly 不
暴露、spec.readOnly=false。全量 181 测试（adapters 97）、格式 105 文件、架构
60 文件、analyze/Windows Release 通过；见 quality §4.38。文件重命名等
resource operations/任意 WorkspaceEdit 暂不支持。

**LH-12 补充（2026-12-20，Dart LSP 工作区符号搜索 code_workspace_symbols）**：
`dart_lsp_client.dart` 新增 `DartLspWorkspaceSymbol`（name/kind/containerName/
location.uri+range 解析）、`readDartWorkspaceSymbols`、`_withDartWorkspaceConnection`
与 `initializeWorkspace`（无 didOpen）；真实 server 在分析完成前
`workspace/symbol` 返回空，新增 `waitForAnalysisIdle()` 读取
`$/analyzerStatus` 直到 `isAnalyzing:false` 后再查询（不使用固定 sleep，超时走
既有 deadline/kill）。edit 工具面新增只读 `code_workspace_symbols`（readonly
不暴露）：query 非空 trim/≤300、max_items 1–100（默认20）、timeout_ms
1000–60000（默认20000）；输出 `- Kind name [container=…] range=L:C-L:C path=rel`、
workspace 内文件查询时 SHA-256、workspace 外 URI 标注不 hash、去重、Summary 与
max_items 截断、整段≤12000 字符。不写文件/不建 `.dart_tool`/不改
`_observedHashes`；无新依赖/无 prompt 资产变化；schema 源码块约 1249 字符
（非零 token）。真实临时 Dart 多文件包 + 真实 language server 回归（不 mock，3
测试）：`Widget` → WidgetModel/lib/a.dart+hash，`doWork` → Method
container=WidgetModel，`useWidget` → Function/path=lib/b.dart，无匹配 empty，
max_items=1 截断，readonly/edit 暴露，空/坏 query/缺 Dart error，假慢 `.bat`
1000ms timeout kill；搜索后未 read 的 edit 仍被拒。全量 184 测试（adapters 100）、
格式 106 文件、架构 60 文件、analyze/Windows Release 通过；见 quality §4.39。

**LH-13 补充（2026-12-20，Dart LSP 格式化 code_format）**：`dart_lsp_client.dart`
新增 `readDartFormattingEdits`（真实 LSP `textDocument/formatting`，options
tabSize=2/insertSpaces=true；等 `waitForAnalysisIdle()` 至 `$/analyzerStatus
isAnalyzing:false` 再请求：didOpen 后立刻 formatting 返回空，已实测）。edit
工具面新增 `code_format`（spec.readOnly=false；readonly 不暴露）：path 为
workspace 相对 `.dart`（`_canonicalExisting` containment/symlink 校验）、
`dry_run` bool 默认 false、`timeout_ms` 1000–60000（默认20000）。dry_run 只读
预览（无需 read/不写文件/不改 `_observedHashes`，打印 edits/字符数/old→proposed
sha256 + no files modified）；apply 需 fresh read_file 且 hash 一致，生成 formatted
后写入前再次确认 src hash；no changes → isError=false “Already formatted”；
有变化用 `_originals.putIfAbsent` 保存 pre-format bytes、`_atomicWrite`、read-back
hash 验证、成功后更新 `_observedHashes`；失败尝试恢复 oldBytes 并如实报告。
输出≤12000 字符；无新依赖/无 prompt 资产；schema 块约 1227 字符（非零 token）。
真实临时 Dart 包 + 真实 language server 回归（不 mock，3 测试）：messy.dart
dry-run 预览不改文件/不授予 edit；read 后 apply 真实格式化为 `int add(int a, int b)
{`、`return a + b;`、`class A {`、`final int x;`、read-back verified；再次
code_format → Already formatted；edit_file 无重读成功（observed hash 更新）；
restore_file 回 pre-format 原始字节；未 read/外部改文件 stale 拒绝且不写；missing/
escape/目录/非 dart/dry_run 非 bool/缺 Dart error；readonly 不暴露/spec.readOnly
false；假慢 `.bat` 1000ms 超时 kill。全量 187 测试（adapters 103）、格式 107
文件、架构 60 文件、analyze/Windows Release 通过；见 quality §4.40。仅单文件
全量格式化，无 range 格式化/多文件/保存自动格式化/其它语言 formatter。

**LH-14 补充（2026-12-20，Dart LSP Code Actions 只读预览 code_actions）**：
`dart_lsp_client.dart` 在 `_readMessage` 记录 `textDocument/publishDiagnostics`
（按 URI 保存），`waitForAnalysisIdle`/request 均不丢诊断；新增
`DartLspCodeAction` 解析 CodeAction 与 Command 两形；`readDartCodeActions`
在 didOpen 后等 analysis idle，把光标所在 diagnostic（或显式 range 相交的
diagnostics）作为 context 发 `textDocument/codeAction`。edit 工具面新增只读
`code_actions`（readonly 不暴露）：path+1-based line/column、可选 end_line/
end_column（同时给、>=start、在文件内）、max_items 1–100（默认20）、
timeout_ms 1000–60000（默认20000）；输出候选 `- [kind|Command] title` 及
preferred/disabled/edits 数+files/command 摘要、actions N shown of M、Summary、
max_items 截断、整段≤12000 字符。**只读预览，不应用任何 edit/command**；
不写文件/不建 `.dart_tool`/不改 `_observedHashes`；无新依赖/无 prompt 资产；
schema 约 +1497 字符（非零 token）。真实临时 Dart 包 + 真实 language server
回归（不 mock，3 测试）：use.dart 缺失 import → 4 个真实 Command quick fixes
（Add import of defs.dart / with show / Create class/function WidgetModel；
`command=dart.edit.codeAction.apply`）、quiet.dart 无 actions、显式 range、
max_items=1 截断、坏路径/坏 range/缺 Dart/假慢 .bat 1000ms timeout kill；
readonly 不暴露。真实 server 返回 Command（无 kind/edit），CodeAction 解析路径
已实现但本次响应未覆盖。全量 190 测试（adapters 106）、格式 108 文件、架构
60 文件、analyze/Windows Release 通过；见 quality §4.41。仅预览，应用动作
仍待后续。

**LH-15 补充（2026-12-20，工作区隔离 Git Worktree）**：edit 工具面新增
`worktree_list`（readOnly=true，真实 `git worktree list --porcelain`）、
`worktree_create`/`worktree_remove`（readOnly=false；readonly 不暴露）。要求
workspace canonicalRoot == `git rev-parse --show-toplevel`；name 为安全 slug
1–31 `[A-Za-z0-9][A-Za-z0-9_-]*`，固定路径 `.slh-worktrees/<name>` 与新分支
`slh/<name>`；base 默认 HEAD，拒绝 leading -/whitespace 并
`git rev-parse --verify <base>^{commit}`；真实 `git worktree add -b branch path
commit`，remove 仅对已注册路径且 **不带 --force**（dirty/untracked git 拒绝且
文件/分支保留）、成功后 branch 保留。所有 git 用参数数组、固定 cwd、无 shell、
30s timeout；`.slh-worktrees` 加入 ignoredDirectories；必要时仅向
`.git/info/exclude` 追加 `.slh-worktrees/`（不改 tracked .gitignore；成功 create
后主仓 git status --porcelain 为空）。不自动 merge/commit/push；无新依赖/无
prompt 资产；三 schema 源码块约 637+984+709=2330 字符（非零 token）。真实临时
git 仓库回归（3 测试）：create 隔离/主仓 clean/.git/info/exclude/list；dirty
remove 拒绝且保留；non-git/subdir/非法 name/base/重复 create/未注册目录/
不存在 remove 等 error；readonly 不暴露。全量 193 测试（adapters 109）、格式
109 文件、架构 60 文件、analyze/Windows Release 通过；见 quality §4.42。仅
workspace==git top-level、`project_checks` 尚未针对 worktree。

**LH-16 补充（2026-12-20，worktree 内项目检查 project_checks/run_check workdir）**：
`project_checks` 与 `run_check` 增加可选 `workdir`（workspace 相对目录，默认
canonicalRoot；`_canonicalExisting` containment/symlink、必须目录；空/非 String
或非目录/越界 error）。`project_checks` 从 workdir `_discoverProjectChecks`，
非默认时输出 `workdir: <relative>`（默认文本兼容）；`run_check` 从 workdir
发现 checks、`_captureBash(workdir: workdir)`，正常/background evidence 的
`cwd` 为该目录，其余 PASS/FAIL/attempts/hints/background handoff 不变。
两工具 schema 各增 `workdir` string+说明，源码块约 +241/+225=+466 字符（非零
token）；无新依赖/无 prompt 资产。真实临时 git 仓库 + `worktree_create` 回归
（2 测试）：worktree 内 pubspec 的 `project_checks(workdir)` 发现 dart-analyze；
在 worktree 写入 Dart 错误后 `run_check(workdir)` 实际 FAIL、evidence cwd 在
worktree，主仓文件/status 不变；默认 `run_check` 仍 PASS；两工具 reject 缺/
文件/越界/非字符串/空白 workdir。全量 195 测试（adapters 111）、格式 110 文件、
架构 60 文件、analyze/Windows Release 通过；见 quality §4.43。仅
project_checks/run_check 支持 workdir，其它工具/非 Dart 检查/后台分支未单独
实测。

**LH-17 补充（2026-12-20，worktree 内 Git 状态/差异 git_status/git_diff workdir）**：
只读 `git_status` / `git_diff` 增加可选 `workdir`（workspace 相对目录，默认
canonicalRoot；沿用 `_resolveCheckWorkdir` containment/symlink 必须目录校验）。
`git_status` 在 workdir 运行真实 `git status --short --branch`；`git_diff` 在
workdir 运行真实 `git diff`（保留 staged/--no-ext-diff/--no-textconv），`path`
相对 workdir 解析（默认根旧语义；空/NUL/不存在/越界/不在 workdir 内 error）；
`_git(args, {workdir})` 改用 workingDirectory=workdir；其它 pager/env/12s 不变。
git_status/git_diff description/schema 加 workdir string+说明，源码块约 +331/+457
= +788 字符（非零 token）；无新依赖/无 prompt 资产。真实临时 git 仓库 +
`worktree_create` 回归（2 测试）：worktree 改 README → `git_status(workdir)`
显示 `slh/probe`/README.md，而默认主仓 status 不显示；`git_diff(workdir)` 显示
`-hello`/`+changed in worktree`，path README.md 同样；worktree `git add` 后
staged:true 显示真实 staged diff；`path: nope.txt` does not exist；
`path: ../../README.md`（存在但在 workdir 外）outside workdir；默认
`git_diff(path: README.md)` 仍显示主仓修改；坏 workdir/non-dir/42/escape
error。全量 197 测试（adapters 113）、格式 111 文件、架构 60 文件、analyze/
Windows Release 通过；见 quality §4.44。仅只读 status/diff；commit/merge/stash/
checkout 等写 git 未做。

**LH-18 补充（2026-12-20，原子批量精确编辑 apply_edits）**：edit 工具面新增
`apply_edits`（readOnly=false；readonly 不暴露）。输入 `edits` 非空数组 1–50
项，每项 path（`_canonicalExisting` containment/symlink、现存普通文件）/old_string
非空/new_string/可选 replace_all bool；old==new error。全部先校验；按 path 分组
且同文件保持输入顺序；每个受影响文件必须 fresh `_observedHashes`==当前 SHA-256；
在内存文本顺序 `_countOccurrences`：0→not found error，>1 且未 replace_all→
occurs N times error，replace_all 用 replaceAll；全部预检成功才写：
`_originals.putIfAbsent` 首次原字节、逐文件 `_atomicWrite`、read-back SHA-256、
失败逆序回滚并如实报告（不更新 hash）、成功更新所有 `_observedHashes`；no-op
不写；输出 `Applied N edit(s) across M file(s) atomically.`、每文件 K edit(s)·
old→new sha·read-back verified、restore_file 提示，≤12000 字符；schema 约
1593 源码字符（非零 token）；无新依赖/无 prompt 资产。真实 workspace 回归（3
测试）：a.dart 顺序 3 hunk（old→mid→new 等）+ b.md replace_all 2 处，Applied 4
edits/2 files，hash 更新后 edit_file 无需重读成功，restore_file 回到批量前原
字节；未读部分文件整批拒绝不写、外部改动 stale 拒绝、old 出现两次未
replace_all error、old 不存在、同文件第二 hunk 失败则第一也不落地；invalid
edits/51 项/空/old 空/old==new/replace_all 非 bool/坏 path/目录/`../outside`
error；readonly 不暴露。全量 200 测试（adapters 116）、格式 112 文件、架构
60 文件、analyze/Windows Release 通过；见 quality §4.45。跨文件写失败回滚
路径未做确定性 IO 故障注入。

**LH-19 补充（2026-12-20，Unified Diff 补丁应用 apply_patch）**：edit 工具面新增
`apply_patch`（readOnly=false；readonly 不暴露）。输入非空 `patch`：
标准 unified diff（Git 风格 `diff --git`/`index` 头可跳过、`--- a/path`/
`+++ b/path` 剥 a/b 前缀、old==new path、`@@ -l,s +l,s @@` 多文件多 hunk、
context（含空行）/-/+ 行、新旧行数校验、hunk 引用的旧行号必须精确匹配原行）；
只改已有文件；拒绝空/无 section/无 hunk、/dev/null 新建删除、rename/copy、
Binary files/GIT binary patch、new/deleted/mode 头、quoted path、CR、no-newline
marker、hunk 计数/前缀错误、重复 canonical file section、越界/不存在/目录/
../outside。每个文件需 fresh read_file 且 hash 匹配；源要求非空 LF 且以
newline 结尾（CRLF/no-newline 源 error）；`_applyUnifiedHunks` 逐行校验
context/remove 行并在内存生成新文本；全部预检成功才写：`_originals`
putIfAbsent、`_atomicWrite`、read-back SHA-256、失败逆序回滚并如实报告、成功
更新 `_observedHashes`；无变更不写；输出 Applied unified patch to N file(s)
atomically (H hunk(s))、每文件 hunk 数/+added/-removed、old→new sha、
read-back verified、restore_file 提示，≤12000 字符；schema 约 1439 源码字符
（非零 token）；无新依赖/无 prompt 资产。真实 workspace 回归（3 测试）：
a.dart 1 hunk + b.md 2 hunk 的 a/b 头 diff → 内容正确、hash 更新后 edit_file
无需重读成功、restore_file 回 patch 前；全未读或 b 未读整批拒绝、不写；读后
外部改 a stale 拒绝、不写；context WRONG → context mismatch 不写；invalid 空/
无 diff/新建删除 /dev/null/rename/Binary/计数不足/no-newline marker/../outside/
重复 section 全 error；CRLF 源文件 error 原字节未变；readonly 不暴露。全量
203 测试（adapters 119）、格式 113 文件、架构 60 文件、analyze/Windows Release
通过；见 quality §4.46。不支持 new/delete/rename/copy/binary/no-newline/CRLF/
quoted/fuzzy/空文件；跨文件写失败回滚未做确定性 IO 故障注入。

**LH-20 补充（2026-12-20，apply_patch 兼容性增强）**：apply_patch 现在支持
`\ No newline at end of file` marker（附着上一 hunk 行并校验 old EOF 语义）、
CRLF 源文件（全 CRLF 保持 CRLF；裸 CR/混合换行 error）、空文件/无尾 newline
源文本；通过 `--- /dev/null` 新建文件（目标必须不存在；`_originals` 存 null，
restore_file 删除新建；写后 read-back hash；observed 更新）与 `+++ /dev/null`
删除（需 fresh read_file+hash；newText 必须空；保存原字节后删除文件并移除
observed；restore_file 可恢复）；全部预检后执行，失败逆序回滚并如实报告。
仍拒绝 rename/copy、binary、quoted path、fuzzy、重复 section/非法计数等；
输出含 new file/deleted 标记、hunk、+/-、hash/read-back，≤12000；schema/
description 1439→1595 源码字符（+156，非零 token）；无新依赖/无 prompt 资产。
测试 5 个（原 3 扩展为 5，+2）：no-newline a→b 无尾仍无尾；c 无尾→d 加尾；
CRLF one/two→one/changed 保持 CRLF；空文件加两行（+2/-0）；new file 新建 +
edit_file + restore_file 删除；已存在目标拒绝；未读删除拒绝、读后删除 +
restore_file 恢复；原多文件多 hunk/hash/edit/restore/未读/stale/context
mismatch 回归保持；invalid 空/无 diff/rename/Binary/双侧 /dev/null/计数不足/
../outside/重复 section、marker 不匹配、混合换行都 error 且文件不变。全量
205 测试（adapters 121）、格式 113 文件、架构 60 文件、analyze/Windows Release
通过；见 quality §4.47。仍不做 rename/copy/binary/quoted/fuzzy；跨文件写/删
失败回滚未做确定性 IO 故障注入。

**LH-21 补充（2026-12-20，Dart LSP Hover code_hover）**：edit 工具面新增只读
`code_hover`（readonly 不暴露）。`dart_lsp_client.dart` 新增 `DartLspHover`
（contents 文本 + 可选零基 range）与 `_hoverContentsToText`（MarkupContent/
MarkedString/MarkedString[] 归一）；`readDartHover` 经
`_withDartDocumentConnection`、`waitForAnalysisIdle()` 后发
`textDocument/hover`，null/坏结果/超时语义沿用。工具输入 path + 1-based
line/column + 可选 timeout_ms 1000–60000（默认20000）；复用
`_readDartPositionInput` 校验；输出 header/source line column/sha256/可选 1-based
range/hover 文本，hover null 或空 → No hover information at that position.
（isError=false），整段≤12000；不写文件/不改 `_observedHashes`/不建
`.dart_tool`；schema/description 约 1290 源码字符（非零 token）；无新依赖/无
prompt 资产。真实临时 Dart 包 + 真实 language server 回归（3 测试）：
`WidgetModel()` 悬停得 `(new) WidgetModel()`、Declared in、fenced dart、range
3:13-3:24、source sha256；`describe` 悬停含 String；blank 空行无 hover；hover
后未 read 的 edit_file 仍被拒/文件未变/无 `.dart_tool`；bad line/column/
path/non-dart/缺 Dart error；readonly 不暴露；假慢 .bat 1000ms timeout kill。
全量 208 测试（adapters 124）、格式 114 文件、架构 60 文件、analyze/Windows
Release 通过；见 quality §4.48。仅 Dart；MarkedString[] 归一化未被真实响应
直接覆盖；每次新起 server 等 analysis idle。

**LH-22 补充（2026-12-20，多语言 LSP 只读导航）**：`dart_lsp_client.dart` 抽为
纯 Dart 共享 `language_server_client.dart`，新增 `language_server_registry.dart`
与 ADR 0008。`code_symbols` / `code_definition` / `code_references` / `code_hover`
按 workspace 文件扩展名选择可信 LSP server；内置 Dart、Go（gopls）、C/C++
（clangd）、Rust、Python、TypeScript/JavaScript presets，`SLH_LSP_SERVERS`
进程环境 JSON（≤64KiB，严格校验）可添加任意语言 server；工作区文件/模型输入不能
提供 command/args/env，无 shell/新依赖/常驻 server。Dart 保留 analyzerStatus
readiness 与既有输出/测试；Go/C/C++ 用真实 gopls/clangd 验证 symbols/hover/
definition/references；自定义 fake LSP 子进程验证 languageId、
initialization_options、capability 门和配置拒绝。其余 LSP 工具仍 Dart-only。
全量 214 测试（adapters 130）、格式 116 文件、架构 61 文件、analyze/Windows
Release 通过；见 quality §4.49、task card `lh22-multilang-code-intelligence.md`。

**LH-23 补充（2026-12-20，多语言补全与工作区符号）**：`code_completion` 改为按
path 扩展名选择可信 LSP server（Dart 保留 analyzerStatus/documentSymbol barrier；
真实 gopls Go、clangd C/C++、fake LSP 补全验证）。`code_workspace_symbols` 新增可选
`path`（workspace 相对源文件）选语言 server 并 didOpen 作 seed；非 Dart 在
workspace/symbol 前做有界 documentSymbol barrier（仅当声明），省略 path 默认 Dart
旧语义；真实 gopls/clangd/fake LSP 验证 seed hash、目标 hash、输出边界与错误。
其余 `code_rename_*` / `code_format` / `code_actions` / `code_diagnostics` 仍
Dart-only；无新依赖/工具/prompt 资产，无新模型调用。全量 214 测试（adapters 130；
扩展用例未增测试函数）、格式 116 文件、架构 61 文件、analyze/Windows Release
通过；见 quality §4.50、task card `lh23-multilang-completion-workspace-symbols.md`。

**LH-24 补充（2026-12-20，多语言诊断与 Code Actions）**：共享 LSP client 新增
`LspDiagnostic` 与首 `textDocument/publishDiagnostics` 等待（空列表也算完成、沿用
deadline/timeout/kill）；`code_diagnostics` 对非 Dart 要求显式 1–20 文件、同一
可信 server（Dart 原 analyzer 语义保持），按 severity/code/message/1-based position
SHA-256/max_items/总 timeout 输出并截断，目录/混合 server/超时明确 error；
`code_actions` 按扩展名多语言化，非 Dart 先等首 diagnostics 构造 context，仍只
预览不应用/不写文件。真实 gopls Go 的 UndeclaredName 诊断/actions、clangd C 的
missing-semicolon + implicit function 诊断与 `Apply fix: insert ';'` action、
fake LSP warning/error 过滤/截断/超时与 action preview 通过。无新依赖/工具/prompt
资产；`code_format` / `code_rename_*` 仍 Dart-only。全量 215 测试（adapters 131）、
格式 116 文件、架构 61 文件、analyze/Windows Release 通过；见 quality §4.51、
task card `lh24-multilang-diagnostics-code-actions.md`。

**LH-25 补充（2026-12-20，多语言格式化与受控重命名）**：`code_format` 按扩展名
选可信 LSP server，真实 `textDocument/formatting`；dry_run 只读、apply 保留
read-before-edit/hash/写入前复核/`_atomicWrite`/read-back/失败恢复/restore_file；
真实 gopls Go、clangd C、fake LSP 格式化验证。`code_rename_preview/apply` 按
扩展名多语言化，gopls 跨文件 rename（main.go+use.go）与 clangd C rename 的预览/
应用/restore 通过；`new_name` 对 .dart 保持严格标识符校验，其他语言用保守非空/
≤200/无空白控制字符规则；应用仍要求全部受影响文件 fresh read/hash、UTF-16 range
校验/逆序应用、原子写/失败回滚，不应用 resource ops/越界编辑。fake LSP 自定义
语言 format/rename 写入路径也通过。无新依赖/工具/prompt 资产；全量 217 测试
（adapters 133）、格式 116 文件、架构 61 文件、analyze/Windows Release 通过；
见 quality §4.52、task card `lh25-multilang-format-rename.md`。

**LH-26 补充（2026-12-20，真实多语言 server 验证与协议兼容加固）**：真实
pyright 1.1.414、typescript-language-server 6.1.0 + TypeScript 5.9.3、
rust-analyzer 1.98.1 验证 Python/TS/Rust 内置 presets（条件测试，`.local` 临时
工具/rustup 组件不进入依赖）。修复 diagnostic URI 匹配（pyright `%3A`、Rust 小写
盘符；`_lspUriKey` 只影响内部匹配），补齐非 Dart client capabilities
（publishDiagnostics/completion/codeAction/rename/formatting；TS 开始真实推送诊断，
clangd 返回真实 CodeAction literal quickfix preview），内置 Rust 增加
`experimental.serverStatusNotification` quiescent readiness（hover/definition 修复），
Windows LSP 清理用 `taskkill /PID /T /F` 收尾包装器子进程；fake LSP 验证
publish capability 与 alternate URI。全量 220 测试（adapters 136）、格式 117 文件、
架构 61 文件、analyze/Windows Release 通过；见 quality §4.53、task card
`lh26-language-server-preset-hardening.md`。

**LH-27 补充（2026-12-20，任意语言 LSP 的 settings 与 readiness 配置）**：
`SLH_LSP_SERVERS` server 条目支持可信可选 `settings`（JSON object）与
`wait_for_server_status`（boolean）；有 settings 时客户端声明
`workspace.configuration=true`，对 `workspace/configuration` 的每个 item 按
`section` 返回精确 key/点分嵌套值（无 section 返回完整 settings，缺失返回 null，
无 settings 保持全 null）。自定义 server 可 opt-in 复用内置 Rust 的
`experimental/serverStatusNotification` quiescent 等待。严格校验错类型 fail-closed；
fake LSP 主动请求 3 个 section item 并断言配置 log、14 次 didOpen 与全回归保持；
无新依赖/工具/模型可见 description（R1 +0 token）。全量 220 测试（adapters 136）、
格式 117 文件、架构 61 文件、analyze/Windows Release 通过；见 quality §4.54、
task card `lh27-lsp-settings-and-readiness.md`。

**LH-28 补充（2026-12-20，工作区符号自动语言选择）**：`code_workspace_symbols`
省略 `path` 不再一律 Dart：按根 manifest 固定优先级 pubspec.yaml→Dart、
go.mod→Go、Cargo.toml→Rust、pyproject/requirements/setup/pyright→Python、
tsconfig.json→TypeScript、compile_commands/CMakeLists→C/C++ 选择 server；全部
缺失回退 Dart；识别 manifest 但 server 不可用 fail-closed。非 Dart 自动选同扩展
源文件作 seed（`_walk` 有界、先浅层后字典序），无匹配源文件明确 error；输出新增
`selection: explicit path|auto: <manifest>|default Dart (...)`，显式 path 保持
最高优先。真实 Dart/Go/C/C++/Python/TS/Rust 无 path 回归通过；缺 gopls 自动路径
不回退。description 663→824 字符（+161；path schema 同步更新）。无新依赖/工具/
prompt 资产；全量 220 测试（adapters 136）、格式 117 文件、架构 61 文件、
analyze/Windows Release 通过；见 quality §4.55、task card
`lh28-workspace-symbol-auto-language.md`。

**LH-29 补充（2026-12-20，非 Dart 诊断的目录/工作区扫描）**：
`code_diagnostics` 非 Dart 支持显式目录、显式文件+目录；无 paths 时若根目录识别
非 Dart manifest 则自动选 server 并扫描匹配扩展源文件（固定优先级同 LH-28）。
显式非 Dart 文件优先决定 server，多 server/与 Dart 显式文件混合仍 error；无
manifest 的 Dart 默认旧 analyzer 路径保持。`_walk` 有界过滤/去重/排序；每次最多
20 个文件，零匹配或超限明确 error，不静默截断；Dart analyzer 路径不动。
真实 Go（broken 目录/no paths 根）、C/C++（CMake 根）、Python（pyright `.`）、
TypeScript（无 paths tsconfig）、Rust（`src`）目录诊断回归通过；空目录与 21 文件
超限拒绝。description 709→988 字符（+279）。无新依赖/工具/prompt 资产；全量
220 测试（adapters 136）、格式 117 文件、架构 61 文件、analyze/Windows Release
通过；见 quality §4.56、task card `lh29-diagnostics-workspace-scan.md`。

**LH-30 补充（2026-12-20，单 server 会话批量诊断）**：LSP client 抽出
`_withLanguageServerConnection`、拆分 `initializeSession`/`openDocument`，新增
`LspFileDiagnostics`/`readDiagnosticsBatch`；`_codeDiagnosticsLsp` 先读 UTF-8/
hash 并扣减总 timeout，再一次 batch 在单进程/单连接内 initialize 一次、逐文件
didOpen 等首个 publishDiagnostics（Rust 首文件 quiescent 一次、Dart idle 逐
文件）；footer 标明 N file(s)/one session。真实 Go/C/Rust 多文件夹具通过；新
fake 测试断言 2 文件只 1 次 initialize、2 次 didOpen、alternate URI/publish
capability 仍匹配。R1 +0（description/schema 未改）；新增1测试→**221**（adapters
137）、格式117、架构61、analyze/Windows Release 通过；无新依赖/prompt 资产；
见 quality §4.57、task card `lh30-batch-diagnostics-session.md`。

**LH-31 补充（2026-12-20，单调用多 server 诊断分组）**：`code_diagnostics` 新增
opt-in `all_languages:true`（默认 false 旧行为不变）：显式混合非 Dart server/
目录/no paths 可按可信注册表分组，Dart 不混组（显式 .dart 拒绝；默认 Dart
analyzer 路径不变）；支持扩展才会扫描分组，总文件仍 ≤20（跨组），缺 server/
零匹配/超限 fail-closed。组按 displayName/id、文件按相对路径；各组复用 LH-30
单会话批量诊断；总 timeout 逐组扣减；max_items 按剩余组公平分配并用
onCounts 精确跟踪 total shown；20k 输出动态分配，预算耗尽给 Truncated/
未扫描组名与最终 Summary。fake Alpha/Beta 两 server 显式混合分组、各1 session/
1 didOpen、max_items=2 每组件1 warning；真实 Go+Python all_languages 返回两
组错误。description 988→1188（+200）+schema boolean；新增2测试→**223**
（adapters139）、格式117、架构61、analyze/Windows Release 通过；无新依赖/
prompt 资产；见 quality §4.58、task card `lh31-diagnostics-multi-server-grouping.md`。

**LH-32 补充（2026-12-20，run_check 结构化测试失败摘要）**：新增内部
`test_failure_parser.dart`（架构 61→62）与可选 evidence `test_summary`：仅
kind=test 且内置 dart-test/python-pytest/go-test/rust-test 解析；Dart 进度/
`[E]`、pytest FAILED/ERROR+末计数、Go `--- FAIL`、Cargo quiet/verbose+test result
计数；未知/非 test/无法识别→null（不推断 pass）。run_check 输出加 bounded
`test_summary:`/最多6项 `failed_tests:`，不改 exit code/attempts/timeout/
background/failure_hints/原 JSON；R1 固定 description/schema 未改。unit 样例+
真实 run_check pytest/Go/Cargo + `.local` 真实 Dart run_check 证据；新增2测试→
**225**（adapters141）、格式119、架构62、analyze/Windows Release 通过；无新
依赖/模型调用；见 quality §4.59、task card `lh32-structured-test-summary.md`。

**LH-33 补充（2026-12-20，Node/JS 测试器结构化摘要）**：扩展内部
`test_failure_parser.dart` 的 `_parseNodeTest`：允许 `node-*` 且 kind 含 test
的脚本，解析 Jest `Tests:` 计数+`●` 失败名（忽略 Console）、Vitest `Tests`
计数+`FAIL path > ...`、Node v24 内置 spec `ℹ` 计数+`✖ name (duration)`（重复
去重）/TAP `#` 计数+`not ok N - name`；其它 reporter/非 test→null 保留 generic
hints。真实自动 run_check 新增 Node fixture 断言 `test_summary: node-test
failed=1 passed=1 skipped=0`；ignored `.local/lh33_tools` 临时 Jest 30.5.2/
Vitest 5.1.2 经真实 run_check 探针分别得 `jest failed=1 passed=1 skipped=0 /
failed_tests: adds wrong` 与 `vitest failed=1 passed=1 skipped=0 / failed_tests:
math.test.js > math > adds wrong`。无新 pub 依赖/测试函数/R1 固定描述变更；
**225**（adapters141）、格式119、架构62、analyze/Windows Release 通过；见
quality §4.60、task card `lh33-node-test-summaries.md`。

**LH-34 补充（2026-12-20，run_check 目标测试筛选）**：新增可选 `test_filter`
（string，trim 后非空≤300、拒绝控制字符）；仅四个内置 test check：`dart-test`
用 dart -n/flutter --plain-name，`python-pytest` 追加 -k，`go-test` 重建为
`go test -run <q> ./...`，`rust-test` 追加 cargo filter；其它 check unsupported
error。filter 经 POSIX 单引号 argv 转义（' → '\''），不表达式拼接/eval；正常/
background evidence 增 `executed_command`/可选 `test_filter`（保留原 command），
人读 command 显示实际命令 + test_filter 行；exit code/timeout/background/
attempts/test_summary 保持。真实 pytest/Go/Cargo pass/fail + shell meta 注入无
副作用自动测试；Dart ignored fixture 真实 run_check pass/fail；Flutter 仅确认
--plain-name help flag。description 372→618（+246）+schema；新增2测试→**227**
（adapters143）、格式120、架构62、analyze/Windows Release 通过；无新依赖；
见 quality §4.61、task card `lh34-run-check-test-filter.md`。

**LH-35 补充（2026-12-20，project_checks 更多生态发现）**：project_checks 新增
.NET 根项目（.sln/.csproj/.fsproj/.vbproj→dotnet-test `dotnet test`，source 排序
首文件名）、Maven（pom.xml→maven-test `mvn -q test`）、Gradle（build.gradle.kts
优先/build.gradle→gradle-test；gradlew→`./gradlew test`，仅 gradlew.bat→
`./gradlew.bat test`，否则 `gradle test`，source 标 wrapper）。只做根 manifest
发现/不改执行与过滤；description 330→351（+21）。新发现测试含 wrapper 优先、
bat fallback→**228**（adapters144）、格式120、架构62、analyze/Windows Release
通过；真实 .NET 探针（SDK 11.0.101 临时 xUnit AddsWrong）经 run_check
`dotnet-test` 返回 FAIL/exit1/generic hints Expected3 Actual2；Maven/Gradle 本机
未安装仅做发现单测，不声称执行通过；无新 pub 依赖；见 quality §4.62、task card
`lh35-project-check-ecosystems.md`。

**LH-36 补充（2026-12-20，dotnet test 结构化摘要）**：`test_failure_parser.dart`
在 `kind=test`/`dotnet-test` 路由 `_parseDotnetTest`：从末行解析英文
Failed/Passed/Skipped 与中文 失败/通过/已跳过 计数（含全角冒号），失败名取
`Failed/失败 <name> [N ms]` 与 `[xUnit.net ...] <name> [FAIL]` 行去重；pass-only
failed0；build/restore error 保持 null。unit 真实中/英文样例（SDK 11.0.101）+
pass-only/error；ignored `.local/lh35_probe/dotnet/SlhProbe` 经真实 run_check
默认中文 & `DOTNET_CLI_UI_LANGUAGE=en VSLANG=1033` 都输出
`test_summary: dotnet-test failed=1 passed=1 skipped=0` /
`failed_tests: SlhProbe.UnitTest1.AddsWrong`。无新增测试函数/工具/依赖/R1 固定
描述变化；**228**（adapters144）、格式120、架构62、analyze/Windows Release
通过；见 quality §4.63、task card `lh36-dotnet-test-summary.md`。

**LH-37 补充（2026-12-20，.NET/Maven/Gradle test_filter）**：
`_commandWithTestFilter` 增至 7 个内置 test id：dotnet-test→`--filter <q>`、
maven-test→`-Dtest=<q>`、gradle-test→`--tests <q>`；单引号/校验/evidence 字段沿用。
description 618→700（+82）、unsupported 文案列全7个。自动测试新增 Maven/Gradle
missing-tool 真实 run_check：evidence executed_command 分别为
`mvn -q test -Dtest='Example Test'`、`gradle test --tests 'Example Test'`（工具
缺失 exit 失败，未证语义）；真实 dotnet xUnit 经 `.local/probe_dotnet_filter.dart`：
AddsOk filter PASS/exit0/1322ms/summary failed0 passed1 skipped0；AddsWrong filter
FAIL/exit1/1734ms/failed_tests AddsWrong。新增1测试→**229**（adapters145）、格式
120、架构62、analyze/Windows Release通过；无新依赖；见 quality §4.64、task card
`lh37-ecosystem-test-filters.md`。

**LH-38 补充（2026-12-20，Node/Jest/Vitest test_filter）**：`_ProjectCheckSpec`
增 nodeManager/nodeScriptBody（仅 package.json Node 检查，内存元数据）；
`_nodeTestRunner` 识别 `node --test`/Jest/Vitest 脚本体与路径 token；node-* 且
kind 含 test 时经 npm 或 pnpm 追加原生过滤参数：Node `--test-name-pattern=<q>`、
Jest/Vitest `-t <q>`（npm 需 `--`，pnpm 不能加 `--`）；yarn/bun/未知脚本/
未识别 runner error。description 700→824（+124）；自动测试 Node 内置真实
npm+pnpm pass/fail/unsupported；ignored `.local` Jest/Vitest 手探针 pass/fail。
新增1测试→**230**（adapters146）、格式120、架构62、analyze/Windows Release通过；
无新 pub 依赖；见 quality §4.65、task card `lh38-node-test-filter.md`。

**LH-39 补充（2026-12-20，run_check 每 attempt 证据）**：runCheck 增加与
attempts 对齐的 attemptCaptures；每个 capture 写独立
`<base>.attempt<N>.stdout.log`/stderr，attempts[i] 增 stdout_log/stderr_log 与
可选 test_summary；backgrounded 无 capture 不伪造。顶层字段仍来自最后尝试；
attempts>1 时人读增 `attempt N test_summary:` / 失败名行（顶层仍最终）。pytest
缺 passed 计数推断 0。真实 flaky pytest fixture（首次 assert False、第二次通过）
attempts=2 自动测试验证 exit1→0、首轮摘要/日志、次轮通过、最终 PASS。
新增1测试→**231**（adapters147）、格式120、架构62、analyze/Windows Release
通过；见 quality §4.66、task card `lh39-per-attempt-evidence.md`。

**LH-40 补充（2026-12-20，Maven/Gradle 真实验证）**：ignored `.local/lh40_tools`
安装真实 Maven 3.9.11 与 Gradle 9.9.4（SHA256 校验；Gradle 8.14.3 配 Java 25
不支持，改用 9.9.4，JUnit fixture 补 junit-platform-launcher）；ignored
`.local/lh40_probe/{maven,gradle}` + `.local/probe_lh40_jvm.dart`：真实 run_check
maven-test filter `MathTest#addsOk` PASS/exit0/1882ms、`addsWrong` FAIL/exit1/
2912ms；gradle-test `MathTest.addsOk` PASS/exit0/3199ms、`addsWrong` FAIL/exit1/
3213ms；无 test_summary（parser 未实现）。临时工具/fixture 未入库，无源码/
测试改动；基线仍 **231**（adapters147）、格式120、架构62；见 quality §4.67、
task card `lh40-real-jvm-verification.md`。

**LH-41 补充（2026-12-20，Maven/Gradle 结构化测试摘要）**：`test_failure_parser`
增 maven-test/gradle-test 路由：Maven 取最后 `Tests run: T, Failures:F, Errors:E,
Skipped:S`，failed=F+E/passed=T-failed-S，失败名取 `name -- Time elapsed ...
<<< FAILURE!/ERROR!`（回退 summary 名单行）；Gradle 解析 `Suite > method() FAILED`
→ `Suite.method`、`N tests completed, F failed[,S skipped]`。pass-only
（mvn -q warnings / Gradle BUILD SUCCESSFUL）无计数→null。修复 Gradle 正则跨行
把任务行 `> Task :testClasses UP-TO-DATE` 拼入伪名，unit 样本加该行后真 run_check
只留 `MathTest.addsWrong`。真实 run_check：Maven `MathTest#addsWrong`/`#*`
summary failed1 passed0/1；Gradle `MathTest.addsWrong`/`MathTest` summary
failed1 passed0/1；unit 真样本断言（无新增函数）→**231**（adapters147）、格式120、
架构62、analyze/Windows Release通过；见 quality §4.68、task card
`lh41-jvm-test-summaries.md`。

**LH-42 补充（2026-12-20，CMake/CTest 发现与 test_filter）**：
`_discoverProjectChecks` 发现根 `CTestTestfile.cmake`（`ctest --output-on-failure`）
或根 `build/CTestTestfile.cmake`（`ctest --test-dir build ... --output-on-failure`）；
build/CMakeCache 含 `CMAKE_CONFIGURATION_TYPES` 时加 `-C Debug`；不自动配置/扫描
其它目录。`_commandWithTestFilter` 增 ctest-test `-R <quoted>`；描述 +28
（project_checks +7/run_check +21）与错误列表更新。自动测试新增真实 CMake
（`LANGUAGES NONE` adds_ok/adds_wrong）configure + project_checks + run_check
filter PASS/FAIL/证据 + root fallback，需 bash+cmake+ctest 否则跳过；ignored
`.local/lh42_probe/cpp` 手探针 PASS/exit0/112ms、FAIL/exit8/108ms，无 test_summary
（parser 留后续）。新增1测试→**232**（adapters148）、格式120、架构62、analyze/
Windows Release通过；见 quality §4.69、task card `lh42-ctest-discovery-filter.md`。

**LH-43 补充（2026-12-20，CTest 结构化测试摘要）**：`test_failure_parser` 增
ctest-test `_parseCTest`：取 `N% tests passed, F tests failed out of T` 的 F/T，
`***Skipped` 计 skipped、passed=T-F-skipped（负值截0）；总结缺失时有状态行
回退；失败名取 `The following tests FAILED:` 的 `N - name (status)` 行，回退
`***Failed`/`***Not Run` 状态行。真实 CTest 样本 unit 断言 pass/fail/mixed/
error null；ignored `.local/probe_lh40_jvm.dart` 真 run_check：`adds_ok$` PASS/
summary failed0 passed1 skipped0；`adds_wrong$` FAIL/summary failed1 passed0
skipped0/failed_tests adds_wrong；`adds_` mixed failed1 passed1 skipped0。
无新测试函数/工具/依赖/description；**232**（adapters148）、格式120、架构62、
analyze/Windows Release通过；见 quality §4.70、task card `lh43-ctest-test-summary.md`。

**LH-44 补充（2026-12-20，code_implementation）**：新增只读 `code_implementation`
（真实 `textDocument/implementation`，capability `implementationProvider`）；
复用 `_codeNavigation` 校验/hash/去重/截断/12000 输出，新增独立头部/Summary/
空结果/error 标签；不写文件/不改 observed hash。Dart LSP fixture Shape→Square/
Circle（range 5:7-5:13、10:7-10:13）、abstract area→7:10/12:10、main none、
max_items=1 truncation；Go gopls Speaker→Dog/Speak→Dog.Speak 手探针。新增1测试→
**233**（adapters149）、格式120、架构62、analyze/Windows Release通过；新 tool
description 575 字符；见 quality §4.71、task card `lh44-code-implementation.md`。

**LH-45 补充（2026-12-20，code_type_definition）**：新增只读 `code_type_definition`
（真实 `textDocument/typeDefinition`，capability `typeDefinitionProvider`）；
复用 `_codeNavigation` 校验/hash/去重/截断/12000 输出与 type definitions 标签；
不写文件/不改 observed hash。Go gopls 真实验证 `var s Speaker = Dog{}` 的变量/
用法 → Speaker range=3:6-3:13、1 shown of1、hash、无绝对路径；Dart analyzer 在
测试位置返回 No type definition found（未验证非空结果，不声称）。新增1测试→
**234**（adapters150）、格式120、架构62、analyze/Windows Release通过；新 tool
description 562 字符；见 quality §4.72、task card `lh45-code-type-definition.md`。

**LH-46 补充（2026-12-20，code_signature_help）**：新增只读
`code_signature_help`（真实 `textDocument/signatureHelp`，capability
`signatureHelpProvider`）；新增 `LspSignatureHelp`/parameter/signature 模型与
文档/偏移标签解析；输出 active_signature/active_parameter、signature/parameter
（active 标记）、文档（单行裁剪）、Summary/Truncated，≤12000；不写文件/不改
observed hash。Dart 真实验证 `print` signature/参数/文档/active 索引与 `area()`
无参签名、main 无帮助；新增1测试→**235**（adapters151）、格式120、架构62、
analyze/Windows Release通过；新 tool description 610 字符；见 quality §4.73、
task card `lh46-code-signature-help.md`。

**LH-47 补充（2026-12-20，C4 只读 browser_screenshot）**：新增 `browser_screenshot`
（仅 observe 模式；显式 http(s)、width 320..3840 默认1280、height 200..2160 默认720）；
headless Chrome/Edge 输出 PNG 到 OS temp `slh_browser_screenshots/`，校验 PNG
signature/IHDR，返回路径/bytes/实际尺寸/sha256，>16MiB 或失败/超时删除产物，
独立 profile 清理；不输入/不读本地文件/不改 workspace；description 373 字符。
新增2测试（非 http 拒绝、真实本地页 640x480 PNG/sha/bytes/workspace empty）→
**237**（adapters153）、格式120、架构62、analyze/Windows Release通过；ignored
探针真实 800x450 PNG 并经 read_image 检视；见 quality §4.74、task card
`lh47-browser-screenshot.md`。

**LH-48 补充（2026-12-20，code_call_hierarchy）**：新增只读 `code_call_hierarchy`
（真实 prepareCallHierarchy + incomingCalls/outgoingCalls，capability
`callHierarchyProvider`）；同 fresh session 对首个 prepared item 查直接一层
caller/callee，输出 prepared/caller/callee ranges、call_site、目标 SHA-256、
Summary/Truncated（≤12000），无 prepared item 明确消息；不改文件/observed hash。
gopls 真实验证 helper incoming 2 callers（caller/another，call_site 8:9-8:15/
12:9-12:15）、caller outgoing helper（range3:6-3:12）、max_items=1 截断、
invalid direction error；新增1测试→**238**（adapters154）、格式120、架构62、
analyze/Windows Release通过；新 tool description 744 字符；见 quality §4.75、
task card `lh48-code-call-hierarchy.md`。

**LH-49 补充（2026-12-20，code_document_highlights）**：新增只读
`code_document_highlights`（真实 textDocument/documentHighlight，capability
`documentHighlightProvider`）；仅单文件，输出 kind=text/read/write/unknown +
1-based range、source SHA-256、Summary/Truncated，≤12000；不写文件/不改
observed hash。Dart 真实验证 area 4 highlights（3 write +1 read）、shape 2
highlights、max_items=1 截断；新增1测试→**239**（adapters155）、格式120、
架构62、analyze/Windows Release通过；新 tool description 552 字符；见 quality
§4.76、task card `lh49-code-document-highlights.md`。

**LH-50 补充（2026-12-20，跨 server LSP 真实验证）**：新增2个条件真实 server
测试（TypeScript language server + pyright）；不改产品代码。TS：implementation
Shape→Square、typeDefinition shape→Shape、signatureHelp add 参数 active0；
callHierarchy 未声明 capability → 明确 error；documentHighlights area 3 read。
Python：implementation 未声明 capability → error；typeDefinition 空结果；
signatureHelp add；callHierarchy add→use call_site18:12-18:15；documentHighlights
area 1 read。新增2测试→**241**（adapters157）、格式120、架构62、analyze/Windows
Release通过；无新依赖/模型调用；capability 差异如实 fail-closed；见 quality
§4.77、task card `lh50-cross-server-verification.md`。

**LH-51 补充（2026-12-20，只读 git_log）**：只读工具面新增 `git_log`
（workdir/path 可选、max_items 1..100 默认20，≤16000）；复用 `_resolveCheckWorkdir`
与 `_git` 无 pager/外部 helper；`git log --no-color --date=short
--format=%h<TAB>%ad<TAB>%an<TAB>%s --max-count=N`；path containment/symlink/
arg `--` 边界；真实临时 repo 3 commits 验证 newest-first、author、中文 subject、
max_items=2、path lib/a.dart 过滤、缺失/越界 error；worktree bad workdir 循环
含 git_log。新增1测试→**242**（adapters158）、格式120、架构62、analyze/Windows
Release通过；新 tool description 379 字符；首跑 Node test_filter 偶发失败、
单跑与全量重跑通过（详见 quality §4.78）；见 task card `lh51-git-log.md`。

**LH-52 补充（2026-12-20，只读 git_show）**：只读工具面新增 `git_show`
（rev 必填、workdir/path 可选、stat_only；24000 字符预算）；rev 安全校验
（≤200、非 `-` 开头、无空白/控制）；`git show --no-color --no-ext-diff
--no-textconv --date=short --format=fuller [--stat|--patch] <rev> [-- <path>]`；
真实 repo 2 commits 验证 patch/stat_only/path filter，`-p`/缺 rev/未知 rev/
越界 path 错误；worktree bad workdir 循环与工具列表含 git_show。新增1测试→
**243**（adapters159）、格式120、架构62、analyze/Windows Release通过；新 tool
description 434 字符；见 quality §4.79、task card `lh52-git-show.md`。

**LH-53 补充（2026-12-20，只读 git_blame）**：只读工具面新增 `git_blame`
（path 必填、workdir 可选、start_line 默认1、max_items 1..100 默认20，≤16000）；
path containment/symlink/现有文件；本地行数 clamp，`git blame --date=short
--abbrev=12 -L start,end -- path`；真实 repo 2 commits 验证 hashed/作者/日期/
changed/TODO、范围/越界/缺失/目录/escape；首实现错误 `--no-color` 在真实 git
被拒绝后移除并回归。新增1测试→**244**（adapters160）、格式120、架构62、
analyze/Windows Release通过；新 tool description 378 字符；见 quality §4.80、
task card `lh53-git-blame.md`。

**LH-54 补充（2026-12-20，browser_screenshot full_page）**：`browser_screenshot`
新增可选 full_page bool（description 377→477 字符）；full_page 走 CDP
Page.getLayoutMetrics cssContentSize.height + captureBeyondViewport clip，
长页上限16384px/16MiB/15s load 超时，OS temp PNG path/bytes/尺寸/sha，失败清理；
viewport Chrome CLI 路径不变。真实本地长页 min-height1600px 验证 viewport
640x480 与 full_page 640x>=1600 PNG/hash/bytes/workspace empty；测试数仍244
（adapters160）、格式120、架构62、analyze/Windows Release通过；见 quality
§4.81、task card `lh54-browser-screenshot-full-page.md`。

**LH-55 补充（2026-12-20，code_call_hierarchy max_depth）**：新增可选
max_depth 1..3（默认1），同一 fresh LSP session 递归 incoming/outgoing，增
LspCallHierarchyCall.children/nodeBudgetReached；祖先 key 环保护、maxItems
总节点预算；depth1 旧输出保持。gopls helper incoming depth2 → nodes4、
caller[0.0]/caller[1.0] main、call_site16:10-16:16/16:20-16:27；max_items2
→ nodes2 + node budget Truncated、caller[1]省略；main outgoing depth2 手探针
嵌套 helper/call_site8:9-8:15 与 12:9-12:15。description 744→859 字符；测试数
仍244（adapters160）、格式120、架构62、analyze/Windows Release通过；见
quality §4.82、task card `lh55-call-hierarchy-depth.md`。

**LH-56 补充（2026-12-20，git_diff stat_only）**：`git_diff` schema 增可选
`stat_only` bool，description 313 字符；true 追加 `--stat` 只返回 diffstat，
保留 workdir/path/staged/extensions 校验，false 旧 patch 不变。扩展真实 git
测试验证 `lib/a.dart |`/`1 file changed` 且不含 `-final a = 1;`/`+changed`；
测试数仍244（adapters160）、格式120、架构62、analyze/Windows Release通过；
见 quality §4.83、task card `lh56-git-diff-stat.md`。

**LH-57 补充（2026-12-20，code_type_hierarchy）**：新增只读 `code_type_hierarchy`
（真实 prepareTypeHierarchy + typeHierarchy/supertypes/subtypes，capability
typeHierarchyProvider，复用 hierarchy item raw/range）；shape gopls fixture
Speaker interface/Dog/Cat：Speaker subtypes→Cat/Dog（range11:6-11:9/7:6-7:9），
Dog supertypes→Speaker（range3:6-3:13），max_items1 截断，invalid direction；
输出 prepared/related/hash/Truncated ≤12000。新增1测试→**245**（adapters161）、
格式120、架构62、analyze/Windows Release通过；新 tool description 684 字符；
见 quality §4.84、task card `lh57-code-type-hierarchy.md`。

**LH-58 补充（2026-12-20，browser_screenshot selector）**：`browser_screenshot`
新增可选 selector（description 477→576 字符），selector 非空≤200/无 NUL；
与 full_page 互斥；CDP Runtime.evaluate querySelector+bounding rect/scroll，
clip 捕获元素 PNG，≤16384px/16MiB、无匹配/零面积/超时 error 清理。真实
测试页 #box 300x120 验证 selector/宽高/bytes/hash/workspace empty；#missing
与 conflict error；旧 viewport/full_page 断言保持；测试数仍245（adapters161）、
格式120、架构62、analyze/Windows Release通过；见 quality §4.85、task card
`lh58-browser-screenshot-selector.md`。

**LH-59 补充（2026-12-20，只读 git_branch_list）**：只读工具面新增
`git_branch_list`（workdir/max_items 1..200 默认50，description 306 字符）；
for-each-ref HEAD/refname/objectname/upstream；兼容空 upstream 省略字段；
current `* <name> hash=...`、非 current 缩进；真实 repo current+zz-feature/lh59
验证 2 shown of2、max_items1/Truncated；worktree bad workdir 循环含新工具。
新增1测试→**246**（adapters162）、格式120、架构62、analyze/Windows Release
通过；见 quality §4.86、task card `lh59-git-branch-list.md`。

**LH-60 补充（2026-12-20，selector 非法 CSS 诊断）**：`Runtime.evaluate`
返回 exceptionDetails 时不再误报 No element matched；取 exception.description/
text 裁剪为 `Invalid CSS selector "<selector>": <detail>` error；description/
schema/成功路径不变。扩展 observation 测试：selector "[" → Invalid CSS selector
"[" 且不含 No element matched；#box 300x120/#missing/conflict/full_page/viewport
保持；测试数仍246（adapters162）、格式120、架构62、analyze/Windows Release
通过；见 quality §4.87、task card `lh60-selector-invalid-css.md`。

**LH-61 补充（2026-12-20，code_selection_range）**：新增只读
`code_selection_range`（真实 textDocument/selectionRange，capability
selectionRangeProvider，LspSelectionRange parent 链 depth≤32）；gopls
Speaker line3 col7 →4 nested ranges 3:6-3:13→3:6-5:2→3:1-5:2→1:1-20:2；
line18 col16 →6 ranges（18:6-18:23、15:13-20:2、1:1-20:2）；max_items2
截断 2 shown of4；description588；新增1测试→**247**（adapters163）、格式120、
架构62、analyze/Windows Release通过；见 quality §4.88、task card
`lh61-code-selection-range.md`。

**LH-62 补充（2026-12-20，code_folding_range）**：新增只读
`code_folding_range`（真实 textDocument/foldingRange，capability
foldingRangeProvider）；gopls 8 ranges：lines3-5 start_col25 end_col1、
lines15-20 start14 end1、lines19-19 start10 end19；max_items2 →2 shown of8
+ Truncated 8 total；missing/noPath error；description520；新增1测试→**248**
（adapters164）、格式120、架构62、analyze/Windows Release通过；见 quality
§4.89、task card `lh62-code-folding-range.md`。

**LH-63 补充（2026-12-20，git_diff rev 比较）**：`git_diff` schema 增可选
`rev`（description 313→472 字符），校验非空/≤200/不以 "-" 开头/无空白或
控制字符；git args 追加 rev，staged 将 index 与 rev 比较，stat_only 兼容；
未设 rev 旧语义不变。真实 repo：rev HEAD 输出 `-final a = 1;`/`+changed`；
rev+stat_only `lib/a.dart |`/`1 file changed`；staged+rev 也生效；非法和空 rev
error；新增1测试→**249**（adapters165）、格式120、架构62、analyze/Windows
Release通过；见 quality §4.90、task card `lh63-git-diff-rev.md`。

**LH-64 补充（2026-12-20，git_branch_list remotes/detached HEAD）**：
`git_branch_list` description 306→466 字符，增 include_remotes(bool 默认 false)；
for-each-ref 加完整 ref 字段，include_remotes 加 refs/remotes、过滤 symbolic
.../HEAD；remote 行 `remote origin/main hash=...`；detached 用 rev-parse 检测，
输出 `HEAD: detached at <short>` 且无 `*` 当前行。真实 repo 验证默认2分支/
include_remotes3分支/origin HEAD过滤/detached；新增1测试→**250**（adapters166）、
格式120、架构62、analyze/Windows Release通过；见 quality §4.91、task card
`lh64-branch-list-remotes-detached.md`。

**LH-65 补充（2026-12-20，只读 git_tag_list）**：只读工具面新增
`git_tag_list`（workdir/max_items 1..200 默认50，description317 字符）；
for-each-ref refs/tags 取 tag/objectname/peeled/objecttype/creatordate/subject；
annotated 优先 peeled 目标 short hash；真实 repo lightweight v1.0.0(type=commit)
+ annotated v2.0.0(type=tag, peeled 同 commit hash, subject Release two)；
max_items1 →1 shown of2 + Truncated；worktree/read-only 列表含新工具；新增1
测试→**251**（adapters167）、格式120、架构62、analyze/Windows Release通过；
见 quality §4.92、task card `lh65-git-tag-list.md`。

**LH-66 补充（2026-12-20，code_inlay_hints）**：新增只读 `code_inlay_hints`
（textDocument/inlayHint，capability inlayHintProvider）；Go 内置 gopls 设置
gopls.hints 四开关；范围 start_line/end_line 最多500行、max_items、timeout；
客户端按行过滤并排序（gopls 返回范围外/顺序不稳）；真实 fixture 4 hints：
Point/int/a:/b:；line15 only 3 shown of3；max_items1 Truncated；description635；
新增1测试→**252**（adapters168）、格式120、架构62、analyze/Windows Release
通过；见 quality §4.93、task card `lh66-code-inlay-hints.md`。

**LH-67 补充（2026-12-20，git_diff name_only）**：`git_diff` schema 增可选
`name_only`（description 472→558 字符），true 时加 `--name-only` 仅列变更路径；
stat_only+name_only 互斥 error；rev/staged/workdir/path 兼容。真实 repo 修改
lib/a.dart+docs.md：输出仅路径、无 patch/diff --git，rev HEAD同；互斥 error；
新增1测试→**253**（adapters169）、格式120、架构62、analyze/Windows Release
通过；见 quality §4.94、task card `lh67-git-diff-name-only.md`。

**LH-68 补充（2026-12-20，只读 git_merge_base）**：只读工具面新增
`git_merge_base`（workdir/left/right/max_items1..20，description382 字符）；
left/right 安全校验，`git merge-base --all` 输出共同祖先 full hash、无结果/
Truncated；真实 repo feature/main 验证 root full hash、缺失/option-like/
空白/未知 revision error；worktree/read-only 列表含新工具；新增1测试→**254**
（adapters170）、格式120、架构62、analyze/Windows Release通过；见 quality
§4.95、task card `lh68-git-merge-base.md`。

**LH-69 补充（2026-12-20，git_log author/grep 过滤）**：`git_log` schema 增
可选 author/grep（description 更新566 字符），各校验为单行≤200/无控制字符；
args 在 path 前追加 `--author=`/`--grep=`，header 显示过滤；真实 repo 两名作者
+提交消息 needle 验证 author/grep/无匹配/组合/非法输入；新增1测试→**255**
（adapters171）、格式120、架构62、analyze/Windows Release通过；见 quality
§4.96、task card `lh69-git-log-author-grep.md`。

**LH-70 补充（2026-12-20，git_log since/until 日期过滤）**：`git_log` schema
增可选 since/until（description 566→709 字符）；各单行≤200/无控制字符，
args 加 `--since=`/`--until=`，header 显示；真实 repo 验证 since2000含/
until2000无/since2030无/组合含/非法error；实测 git 对 2999 远未来年份解析
异常（仍含提交），测试用2030并记录限制；新增1测试→**256**（adapters172）、
格式120、架构62、analyze/Windows Release通过；见 quality §4.97、task card
`lh70-git-log-date-filters.md`。

**LH-71 补充（2026-12-20，git_diff ignore_whitespace）**：`git_diff` schema
增可选 ignore_whitespace（description 558→606 字符），true 时追加 git
`--ignore-all-space`，兼容 rev/staged/stat_only/name_only/workdir/path。真实
repo 纯空白改动默认显示、ignore_whitespace:true → no output；语义改动仍显示；
新增1测试→**257**（adapters173）、格式120、架构62、analyze/Windows Release
通过；见 quality §4.98、task card `lh71-git-diff-ignore-whitespace.md`。

**LH-72 补充（2026-12-20，git_show name_only/ignore_whitespace）**：
`git_show` schema 增可选 name_only/ignore_whitespace（description563 字符）；
stat_only+name_only 互斥 error；模式 --name-only/--stat/--patch 切换，ignore
whitespace 加 --ignore-all-space；真实 repo 空白-only commit 验证默认 patch、
ignore 隐藏 patch 保留消息、name_only 仅路径无 diff --git、互斥 error；新增
1测试→**258**（adapters174）、格式120、架构62、analyze/Windows Release通过；
见 quality §4.99、task card `lh72-git-show-name-whitespace.md`。

**LH-73 补充（2026-12-21，多模态截图输入与本地 Qwen 视觉实测）**：
`MessageImage`/`Message.images`（PNG/JPEG/WebP/GIF 魔数、≤16 MiB、每消息≤4、
仅 user、token 粗估1200/图）；网关/ContextManager/OpenAI Responses input_image/
Anthropic image block 传导；只读 `read_image`、`browser_screenshot` 自动附 PNG、
CLI `--image`（单 prompt、最多4、loader 错误处理）。真实本地 Strata
`qwen4-35b-a3b-ud-iq4_xs`：15 个确定性截图用例严格13/13通过（OCR/形状/计数/
英文中文UI/代码bug/终端错误/柱状图/双图/JPEG/WebP/GIF/空白），探索性小字通过、
90°旋转图失败（记录为模型边界）；`read_image`与`browser_screenshot`真实模型
工具循环均通过。274 测试（domain43/contracts2/adapters183/UI26/app20）、格式125、
架构64、analyze/Windows Release通过；首轮既有 flaky-retry 单测瞬时失败、隔离与
全量重跑通过；报告 `tool/quality_reports/2026-12-21-multimodal-local-qwen.json`；
见 quality §4.100、task card `lh73-multimodal-image-input.md`。桌面 composer
图片选择/预览未实现；云端视觉未实测。

**LH-74 补充（2026-12-21，多模态 UI/能力边界/交互补齐）**：桌面 composer
附件按钮（仅 vision-enabled 连接/picker 可用）→图片选择、待发缩略图/逐张移除/
错误、图片-only发送、用户气泡 Image.memory 显示、下轮历史图片复用、prompt
composition 1200/图 token 计入（共享 MessageImage.estimatedTokens=1200）；
`ModelProfile.supportsImages`（本地Qwen true、云端false）→
`ChatConnection.visionEnabled`，`SLH_VISION=1/0` 显式覆盖；app 注入
`chatImagePickerProvider`：Windows Win32 GetOpenFileNameW 多选+过滤+解析，
Linux zenity/macOS osascript fallback（未实测）；CLI 交互 `/image`/
`/images`/`/clear-images`，成功发送后清空待发；真实交互 `/image`+OCR prompt
8.4s通过。280测试（domain43/contracts2/adapters183/UI29/app23）、格式128、
架构66、analyze/Windows Release通过；未人工点击Win32原生对话框（解析单测+
fake picker widget测试）、跨平台fallback/云端视觉未实测；见 quality §4.101、
task card `lh74-multimodal-ui-and-capabilities.md`。

**LH-75 补充（2026-12-21，任意语言可信项目检查注册表）**：环境 JSON
`SLH_PROJECT_CHECKS`（最大64KiB、最多64项）可声明自定义 `id`/`kind`/`command`/
可选 `manifest`；配置仅来自进程环境（不读工作区），严格拒绝未知字段/重复与
内置冲突 id/坏类型/多行命令/越界路径/超过上限。manifest 相对发现 workdir，
存在普通文件才出现；非文件/符号链接逃逸 fail-closed。`project_checks` 输出
真实命令与来源，`run_check` 复用既有 bash/timeout/后台/attempts/日志/证据；
自定义项不接受 `test_filter`/内置摘要；错误只影响两个检查工具。5 个新测试覆盖
真实 pass/fail/evidence、workdir/manifest 门控、坏配置拒绝、内置冲突、过滤拒绝；
285测试、格式130、架构67、analyze/Windows Release通过；无新依赖，未运行
Ruby/PHP/Swift 等真实 runner；见 quality §4.102、ADR 0009；未改其他工具权限。

**LH-76 补充（2026-12-21，只读 LSP 文档链接与代码透镜）**：新增 edit 工具面只读
`code_document_links`（真实 `textDocument/documentLink`；1-based range/target URI/
可选 tooltip/源码 SHA-256；只报告，不打开/抓取 target）与 `code_lenses`（真实
`textDocument/codeLens`；有界 1-based range/title/command id；仅当 server 声明
resolveProvider 时最多对前 max_items 项发 `codeLens/resolve` 补元数据；永不执行
command，不回显 arguments/data）。两者按扩展名选既有可信 server，输出≤12000，
max_items 1..100 默认50、timeout_ms 1000..60000；只读不改 hash，readonly 集合
零暴露；非 Dart 初始化客户端能力加 codeLens/documentLink；能力缺失/畸形结果
fail-closed。真实 gopls v0.23.0 返回 3 链接/2 `gopls.generate` 透镜且源码不变；
scripted fake 覆盖 resolve 预算/参数不泄漏/能力缺失/畸形；Dart 内置 server 查询
不报错（返回可为空集）。288测试、格式130、架构67、analyze/Windows Release通过；
无新依赖/prompt 资产；见 quality §4.103、ADR 0008 补记；未在真实 Rust/Python/TS
server 复验新增工具，未执行任何 lens command。

**LH-77 补充（2026-12-21，LSP WorkspaceEdit resource operations 写前拒绝）**：修复
`_parseWorkspaceEdit` 静默忽略 `documentChanges` 中 create/rename/delete 资源操作
的隐患。新增 `LspWorkspaceEdit`（text edits + resource operations）与
`LspResourceOperation`，严格解析必需 URI/options/kind，畸形/未知 kind fail-closed；
`code_rename_preview` 与 `code_actions` 只读报告资源操作（有界、URI 裁剪、明确
NOT applied/不访问目标）；`code_rename_apply` 在读到任意资源操作时、任何写入前
整体拒绝（含数量/kind、no files changed），不再可能只应用文本编辑而漏掉文件结构
操作。普通文本 rename 行为/回滚保持；未实现或授权 resource ops 应用。scripted
fake LSP 覆盖 preview/apply 拒绝零写入/code action 资源操作/畸形 create；真实
gopls/Dart 回归保持。289测试、格式130、架构67、analyze/Windows Release通过；
无新依赖/prompt 资产；见 quality §4.104、ADR 0008 补记。

**LH-78 补充（2026-12-21，自定义检查安全测试筛选模板）**：`SLH_PROJECT_CHECKS`
的 `kind:"test"` 项新增可选 `test_filter_template`（可信进程环境/嵌入覆盖；单行
≤4096、无控制字符、恰好一个 `{filter}`；非 test kind/坏类型/畸形 fail-closed）。
`run_check.test_filter` 用既有 `_bashSingleQuote` 做单参数替换并执行模板；无模板
仍明确拒绝，未给 filter 时仍用原 `command`；evidence 的 `executed_command` 记录
展开结果、`test_filter` 保留原值。真实 bash printf 验证过滤参数与 `x'; touch
injected.txt; #` 注入只作参数且无文件副作用；6 组非法模板配置断言；不新增摘要/
coverage/权限。290测试、格式130、架构67、analyze/Windows Release通过；无新依赖/
prompt 资产；见 quality §4.105、ADR 0009 补记。

**LH-79 补充（2026-12-21，可信 LSP server 的 manifest_files 自动选择）**：
`SLH_LSP_SERVERS` server 条目新增可选 `manifest_files`（1–16 个 workspace 相对
marker 文件、≤240 字符、无控制字符/绝对/盘符/`.`/`..`，`\` 归一，跨自定义
server 大小写不敏感去重；坏类型/空数组/畸形 fail-closed，仍受 64KiB 总限）。
`_detectManifestServer` 先校验配置、按 registry 顺序检查自定义 marker（存在但
server 不可用明确 error），再保留原有固定内置 manifest 优先级；仅检查文件存在，
不读内容/不从工作区取命令。`code_workspace_symbols`（省略 path）与
`code_diagnostics`（目录/no paths）自动选择路径复用该结果，任意自定义语言可
自动 seed/扫描；显式 path/文件路由与所有输出/预算/写权限不变。scripted fake LSP
以 `Gemfile` 实测自动 workspace symbol（selection auto: Gemfile、seed
lib/example.fake）与自动诊断（FAKE_WARN/FAKE_ERROR）；5 组非法 manifest_files
配置拒绝。291测试、格式130、架构67、analyze/Windows Release通过；工具描述/
prompt/schema/依赖零新增（R1 +0）；未在真实 Ruby/Java/Elixir server 复验；
见 quality §4.106、ADR 0008 补记。

**LH-80 补充（2026-12-21，code_actions 只读 codeAction/resolve）**：非 Dart
初始化能力新增 `codeAction.dataSupport` 与 `resolveSupport.properties:
[edit,command]`；`readCodeActions(maxResolutions)` 仅在 `codeActionProvider` 为对象
且 `resolveProvider:true` 时，对缺 edit/command/资源操作的 action 按序调用只读
`codeAction/resolve`（≤max_items），仅接受对象结果，否则 fail-closed；已有内容
或无 provider 不请求。resolve 后的 edit 数/目标文件/资源操作/command id 仍走既有
有界脱敏预览，arguments/data 不输出，绝不执行 command 或应用 edit；原 rename
资源操作写前拒绝保持。scripted fake LSP 实测 resolve 成功/不触发/畸形三路径；
292测试、格式130、架构67、analyze/Windows Release通过；只 `code_actions`
description 增加约 134 ASCII 字符（约 33 token 本地粗估），无新工具/schema/依赖；
未在真实 server 找到 unresolved 样本；见 quality §4.107、ADR 0008 补记。

**LH-81 补充（2026-12-21，code_document_links 只读 documentLink/resolve）**：
`readDocumentLinks(maxResolutions)` 在 `documentLinkProvider` 为对象且
`resolveProvider:true` 时，对 target 缺失的 link 按序发只读
`documentLink/resolve`（≤max_items），仅接受对象结果否则 fail-closed；有
target/无 provider 不请求。只补 target/tooltip，data 不输出，仍不打开/抓取
target；header 改为 never opened or fetched；无 provider 时 `(none)` 保持。
scripted fake LSP 实测 resolve 成功/不请求/数组畸形，文件不变；无新工具/schema/
依赖；`code_document_links` description 516→619 ASCII 字符（+103，约25 token
本地粗估）。293测试、格式130、架构67、analyze/Windows Release通过；未在真实
server 验证 unresolved link；见 quality §4.108、ADR 0008 补记。

**LH-83 补充（2026-12-21，code_completion 只读 completionItem/resolve）**：非 Dart
`completionItem` 客户端能力增加
`resolveSupport.properties:[documentation,detail,additionalTextEdits]`；
`LspCompletionItem` 严格解析 documentation（string/MarkupContent.value）与
additionalTextEdits 计数（非 List 等畸形 fail-closed）；`readCompletion(maxResolutions)`
仅在 `completionProvider` 为对象且 `resolveProvider:true` 时对前 max_items 项调用
只读 `completionItem/resolve`，非对象结果 fail-closed；无 provider 不请求。
`code_completion` 输出有界 `documentation=` 与 `additional_edits=N`，不输出
data/额外编辑文本，不应用/不写文件、不改 hash。fake LSP 实测 resolve 文档/额外
编辑计数、data/编辑文本不泄漏、无 provider 不请求、数组响应 fail-closed、源文件
不变。294测试、格式130、架构67、analyze/Windows Release通过；`code_completion`
description +185 ASCII字符（约46 token本地粗估）；无新工具/schema/依赖；未在
真实 server 触发 resolved 文档样本；见 quality §4.109、ADR 0008 补记。

**LH-84 补充（2026-12-21，只读 LCOV coverage_summary）**：新增 edit 工具面只读
`coverage_summary(path,max_files)` 与 `coverage_lcov.dart` 解析器，读取 workspace
内已有 LCOV 文本报告（≤2MiB，最多5000文件），只解析 `SF`/`DA`/`BRDA`，行/分支
hit 取最大去重，忽略 FN/FNDA/LF/BRF 等元数据；totals、最差行覆盖率优先排序、
文件摘要/≤12 uncovered line samples、max_files 1..100默认20、总输出≤12000；
报告 SHA-256。不运行测试/coverage 工具、不打开 SF 源文件、不写文件/不改 hash；
workspace 外路径脱敏、目录/越界/非法 UTF-8/畸形/超限 fail-closed；readonly 集合
不暴露；无新依赖/prompt。新增 2 个真实 LCOV 文件测试及 296 测试、格式132、
架构68、analyze/Windows Release通过；`coverage_summary` description 573 ASCII
字符（约143 token本地粗估）+path/max_files schema；未接真实 coverage runner
生成报告，仅验证 LCOV 解析/安全边界；见 quality §4.110。

**LH-85 补充（2026-12-21，coverage_summary 支持 Go coverprofile）**：同一只读
`coverage_summary` 按首非空行 `mode:` 识别 Go `go test -coverprofile` 文本
（`set`/`count`/`atomic`），解析 `name.go:line.col,line.col numStmt count` 块：
严格 bounds/statements/count 校验、空/畸形 fail-closed、同 range 去重、≤5000
文件；输出 `format: go coverprofile`、`statement coverage` hit/found%、最差
statement 优先排序、每文件≤8 `uncovered_blocks`（超出 +N），仍 max_files 1..100
默认20/总输出≤12000/报告 SHA-256；路径仅展示标签，不打开/读取源文件、不运行
Go/coverage 工具、不写文件，外部/`..` 路径脱敏，≤2MiB/非法 UTF-8 fail-closed；
仍只读且 readonly 集合不暴露。`coverage_summary` description 573→698 ASCII 字符
（+125，约31 token 本地粗估）、无新工具/schema/依赖；新 `coverage_go_profile.dart`。
真实 `go test -coverprofile=coverage.out ./...`（临时 Go module，Add covered、
Unused 未覆盖）实测报告格式/statement 覆盖/未覆盖块，源与报告字节不变；6 个
Go 非法 profile 拒绝；297测试、格式133、架构69、analyze/Windows Release通过；
尚未在其他 Go 版本/OS 验证；见 quality §4.111。

**LH-86 补充（2026-12-21，coverage_summary 支持 coverage.py JSON）**：同一只读
`coverage_summary` 首非空 `{`/`[` 时按 coverage.py JSON 解析（新
`coverage_python_json.dart`）：严格 JSON/顶层对象/files 非空≤5000/summary 对象；
num_statements/covered_lines 必填 int≥0 且 hit≤found，可选 num_branches/
covered_branches 校验；missing_lines 可选 List<int≥1> 去重排序；输出 Python
header、report/hash、`format: coverage.py JSON`、files、statement/branch coverage、
最差 statement 优先排序及每文件≤12 uncovered_lines（max_files 1..100默认20/
12000/报告≤2MiB/UTF-8/containment 不变）；路径仅标签不打开/读取源文件、外部路径
脱敏、不运行 Python/coverage.py、不写文件；10 个非法 JSON 用例 fail-closed；
`coverage_summary` description 698→852 ASCII字符（+154，约39 token本地粗估），
无新工具/schema/依赖。真实 coverage.py 7.16.1 的
`python -m coverage run --branch --source=. -m unittest test_calc.py` +
`python -m coverage json -o coverage.json` 端到端验证（calc.py/test_calc.py），
输出 Python header/statement+branch 覆盖/uncovered_lines，源与报告字节不变；
298测试、格式134、架构70、analyze/Windows Release通过；仅本机 Windows/该
coverage.py 版本；见 quality §4.112。

**LH-87 补充（2026-12-21，coverage_summary 支持 Istanbul coverage-final.json）**：
同一只读 `coverage_summary` 的 JSON 分派新增 Istanbul（顶层非 `files` map 且
文件值含 `statementMap`/`branchMap`/`s`/`b`），新 `coverage_istanbul_json.dart`
严格解析每文件 `statementMap`/`s`（id/range/行边界/int≥0 hits）与
`branchMap`/`b`（成对/每 branch 对应 List<int≥0>），≤5000文件；区间合并推导
line hit/found（不按大范围展开）与≤12 `uncovered_lines`（区间差集），branch
arm coverage；输出 Istanbul header、report/hash、`format: istanbul JSON`、files、
总 line/branch coverage、最差 line 优先排序文件行；路径仅标签不打开/读取 JS/TS
源文件、外部路径脱敏、不运行 Jest/nyc/Vitest、不写文件，仍 max_files 1..100
默认20/≤12000/≤2MiB/UTF-8/containment；非法 JSON 前缀统一 `Invalid JSON
coverage report`，Istanbul 结构错误 fail-closed。`coverage_summary` description
852→1045 ASCII字符（+193，约48 token本地粗估），无新工具/schema/依赖。1 个
多文件 fixture 测试输出 line 6/10 (60.0%)、branch 1/4 (25.0%)、files3、
`lib/good.js` uncovered_lines=2,3,4、`lib/partial.js` lines 3/4与 uncovered=14、
outside `generated.js [outside workspace]`，报告字节不变；9 个非法 Istanbul
结构拒绝；299测试、格式135、架构71、analyze/Windows Release通过；未用真实
Jest/nyc/Vitest 生成报告，仅同结构 fixture；见 quality §4.113。

**LH-88 修复（2026-12-21，coverage_summary UTF-8 BOM）**：共享入口 `coverageSummary`
对 `utf8.decode(bytes)` 的结果仅在存在前导 U+FEFF 时 `substring(1)` 一次，随后
用于首行/首字符格式分派、JSON decode 与各 parser；修复带 BOM 的 Go/JSON 报告
被误判为 LCOV/非法 JSON 的兼容性缺陷（LCOV 原 parser 会剥 BOM，JSON/Go 不完整）。
报告 SHA-256 仍按原始 bytes；BOM 后非法内容仍 fail-closed；description/schema/
依赖不变（R1 +0）。新增四格式 BOM 回归（LCOV/Go/coverage.py JSON/Istanbul JSON），
均成功且报告字节不变，原 6 个 coverage 测试保持；300测试、格式135、架构71、
analyze/Windows Release通过；见 quality §4.114。

**LH-89 补充（2026-12-21，code_workspace_symbols opt-in all_languages）**：
`code_workspace_symbols` schema 新增 bool `all_languages`（默认 false；
`true` 时与 `path` 互斥，非法类型明确 error）。`_codeWorkspaceSymbolsAllLanguages`
扫描 workspace 源文件，按 `_languageServers.serverForFile` 为每个有匹配文件的
可信 server 取首个 seed（按 server.id 去重），按 displayName/id 排序，逐组顺序
调用既有单-server 逻辑（显式 seed + 原 barrier/workspace/symbol/路径哈希），
共享总 max_items、timeout_ms、输出≤12000；Item/output 预算耗尽时明确 Truncated
并停止后续组；多语言 header/groups/每组 seed/末尾 Summary（总 shown/已运行组数/
总组数）。未改单-server 行为/路由/schema 其它字段；无新工具/依赖/prompt。
description 824→1019 ASCII字符（+195，约49 token本地粗估）+1 bool 属性；双 fake
server 测试（FakeA `.fake`/FakeB `.other`）：2 groups 均返回 FakeThing、seed/path
正确、Summary 2 shown；max_items=1 仅运行 FakeA、Truncated、Summary1/1of2；path
与 all_languages 同用/非 bool 参数 error。301测试、格式135、架构71、analyze/
Windows Release通过；仅 fake server，未做真实多语言仓库完整性对比；见 quality
§4.115。

**LH-90 补充（2026-12-21，run_check flaky retry evidence）**：正常完成路径新增
`flaky = passed && attempts.length > 1`；证据 JSON 总是包含 `flaky` bool
（单次 pass/fail 为 false，重试后通过为 true；background 分支不含假值），human
输出仅在 flaky 时 attempts 行后写 `flaky: true (passed on attempt N after N-1
failing attempt(s); per-attempt evidence retained)`。不改变 attempts 循环/重试
次数/退出码/test_summary/日志路径/失败提示；`run_check` description 926→1028
ASCII字符（+102，约26 token本地粗估），无新工具/schema/依赖。扩展既有真实
pytest retry 测试断言 flaky 输出/JSON true，既有真实 pass/fail evidence 断言
flaky=false；301测试、格式135、架构71、analyze/Windows Release通过；
flaky仅本次重试成功的标记，不是跨运行统计；见 quality §4.116。

**LH-91 补充（2026-12-21，all_languages 真实 Dart+Go 回归）**：生产实现/R1/
schema 不变，仅新增 1 个真实多语言 LSP 测试：临时 workspace 含 `go.mod`+
`main.go`（Widget/Greet）与 `lib/app.dart`（WidgetDart）；本机安装 gopls/dart
时（本机可用，否则跳过）调用 `code_workspace_symbols {'query':'Widget',
'all_languages':true}` 真实启动两个 LSP，断言多语言 header、2 groups、
`groups: Dart (lib/app.dart), Go (main.go)`、两组 `--- ... (seed ...) ---` /
Dart & Go workspace symbol search、WidgetDart 与 Widget、Summary、输出≤12000。
302测试（adapters205）、格式135、架构71、analyze/Windows Release通过；只验证
本机这两个真实 server/一个小 fixture，不证明所有语言/包覆盖；见 quality §4.117。

**LH-92 补充（2026-12-21，coverage_summary 报告上限 8 MiB）**：共享上限
`maxCoverageReportBytes=8*1024*1024`（原2MiB）；`coverageSummary` 声明长度/实际
读取两处检查与 description 更新；仍 workspace containment/UTF-8 严格/BOM 剥离/
字段/5000文件/max_files/≤12000 输出全保留，只读不改文件。有效 >2MiB（约2MiB+100
VER 填充 + SF/DA）LCOV fixture 成功 line1/2、files1；超限用例改 8MiB+1 仍拒绝；
302测试（adapters205）、格式135、架构71、analyze/Windows Release通过；R1 +0
（描述 2→8 同长度），无新工具/schema/依赖；未用真实大型 Istanbul/coverage.py
报告验证，仅大 LCOV fixture；见 quality §4.118。

**LH-93 补充（2026-12-21，coverage_summary 支持 Cobertura XML）**：新
`coverage_cobertura_xml.dart`（无 xml 依赖）受限扫描 `<coverage>`/`<class
filename>`/`<line number hits condition-coverage>`；comments/CDATA/PI允许，
拒绝 `<!DOCTYPE`/未知实体/重复属性/错配未闭合/嵌套>64/未引号属性/`<` in attr；
filename非空/number≥1/hits≥0/0≤condition hit≤found；行 hits 取最大、branch
按 (file,line) 取最大 tuple；仅 class 内 line；路径脱敏不访问源文件。输出
Cobertura header、`format: cobertura XML`、line/branch coverage、最差排序/
≤12 uncovered/max_files/≤12000，≤8MiB/BOM等沿用。description 1045→1214
ASCII字符（+169，约42 token本地粗估），无新工具/schema/依赖。真实 Python
coverage.xml（coverage 7.16.1）成功 line/branch/uncovered/source&XML bytes
不变；11 个 XML 畸形用例拒绝 + `&amp;` 文件名成功；302测试（adapters205）、
格式136、架构72、analyze/Windows Release通过；仅真实 Python 一种 Cobertura
输出，未验证 Java/.NET 等；见 quality §4.119。

**LH-94 补充（2026-12-21，Cobertura XML 边界/BOM 回归）**：仅扩展测试，
生产/R1/schema/依赖不变；BOM 回归 cases 增加第5种 `coverage.xml`（`\ufeff<?xml...
coverage/class/line`）并断言 Cobertura header/bytes 不变；非法输入测试追加合法
XML 边界（XML declaration 单引号、注释中的伪 coverage/class、PI 伪 data、
属性逆序+单引号 `<line hits='1' number='1'/>`、第二行
`condition-coverage='50% (0/2)'`、hits0），断言 line1/2 (50.0%)、branch0/2
(0.0%)、uncovered_lines=2；302测试（adapters205）、格式136、架构72、analyze/
Windows Release通过；仅合成边界，无新真实工具；见 quality §4.120。

### C3. 自动化测试与证据系统 ✅ 最小闭环已完成（2026-12-20）

**实际已交付**：`project_checks` 从真实 manifest 发现检查（Dart/Flutter
`pubspec.yaml`、Node `package.json#scripts` + 锁文件选择包管理器、Python pytest 配置/
conftest、Cargo.toml、go.mod；无不猜；未知 check_id 拒绝），`run_check` 用统一 bash
执行发现到的 check id，返回 PASS/FAIL、真实 exit code、超时、耗时、最多 2 次显式
尝试、启发式 failure hints、输出 tail，并把 JSON+stdout/stderr logs 写到系统临时
`slh_code_evidence/`。`code_workspace.v2` 提示资产引导 `project_checks`→选检查→
`run_check`→调查失败，不删弱测试/不伪造绿色；仅在显式 edit mode 暴露检查执行工具。

**目标**：让“跑过测试”成为**可读、可核对的证据**，而不只是一段 stdout。

**范围**：
- `run_tests`/`run_check` 等测试工具/结果 schema；目标选择（文件/包/测试名，先局部）；
- 项目/语言适配器：Dart/Flutter、JS/TS、Python、Go/Rust 等按优先语料逐步实现；
  只做真实 manifest/命令发现，不硬编码未经核实的标准；
- 测试结果解析（退出码/失败用例/错误摘要/位置/耗时）；超长原文 spill；
- 重试/flaky 策略：只对可解释瞬态有限重试，记录每次尝试；禁止改测试/断言骗绿色；
- 生成/修改测试的约束（任务要求/现有框架/覆盖行为而非实现）；
- 产物：测试日志、截图（若适用）、coverage/Lighthouse/trace 等可追溯引用；
- 质量预算：测试/GUI 自动化 token/时间上限、并发/取消、失败原因；
- 横切质量：硬约束零回退；总体通过率门槛沿用用户 3% 约定；同任务 A/B 记录
  prompt/工具/模型/pack 版本与成本；无证据不宣称稳定。

**范围外**：浏览器/桌面自动化（C4）；无边界全仓全量 E2E；真实云费用无上限调用。

**C3 实际退出证据**：临时真实 Dart 包的 `dart analyze` PASS（exit0、JSON参数/
stdout log）与坏语法 FAIL（exit非0、两次显式尝试、failure hints/evidence）通过；
manifest 检测覆盖 Dart/Node/pytest/Cargo/Go 及来源标签、无脚本不猜；
`code_workspace.v2` 选择与全量测试/构建通过。总测试 134（quality §4.19）。**未做**：
README 中命令提取（目前由 read_file 阅读）、专用测试用例级解析器（当前为启发式
摘要）、目标测试筛 selecting/coverage/完整 flaky 统计、真实多语言项目质量回归；
这些不冒充完成。C4 只读观察切片（§4.20）已完成；LH-95/LH-96 已交付受控输入首切片：隔离浏览器 A + Windows UIA B（均逐调用审批）；完整 CUA/跨平台仍待继续。

### C4. 浏览器与 PC 自动化测试（重点） — 只读观察最小切片已完成（2026-12-20）

**实际已交付**：`createObservationTools` 提供 `browser_snapshot`（只允许显式 http/https URL；
隔离临时 headless Chrome/Edge --dump-dom；20s timeout、DOM 截断≤16000、无点击/输入、
不读 local file；页面内容标记 untrusted）与 `desktop_list_windows`（Windows 只读枚举可见
进程窗口标题/pid/process，最多80项，无键盘鼠标/激活/截图；LH-5 后为 Dart FFI EnumWindows，
原 PowerShell 实现已移除）；
`SLH_OBSERVE=1`（必须在 edit mode + workspace 下）显式开启，prompt 切
`code_workspace.v3`；未设置时完全不暴露观察工具。真实本机 Chrome 网络本地页 DOM
与真实 Windows 窗口列表测试通过，非 http(s) URL 被拒绝。**未做**：浏览器 screenshot、视觉回归、应用/
窗口授权 UI、鼠标键盘输入/焦点、浏览器持久会话或移动端；这些不是“支持输入自动化”。

**LH-1.1 补充（2026-12-20，UIA AX 树）**：`desktop_list_windows` 现在同时返回
`hwnd`（`MainWindowHandle`）；新增只读 `desktop_accessibility_tree`：仅 Windows；
`hwnd` 必须对应当前 UIA 根窗口列表中的顶层窗口；UI Automation Control View 树，
默认 depth 4/最大 8、80/最大 200 节点、12000/最大 16000 字符、20s timeout；只读
role/name/id/class/enabled/offscreen，全部标 untrusted；不调用 pattern、不输入/
聚焦/激活/截图/写文件。observe prompt 升到 `code_workspace.v8`（v7 保留）；未设置
`SLH_OBSERVE` 时零暴露。真实本地窗口 smoke 与边界测试通过，见 quality §4.25；LH-5 后
窗口枚举与 UIA 树改为 Dart FFI、测试探针改为纯 Dart FFI 临时窗口（见 §4.32）。

**LH-1.2 补充（2026-12-20，浏览器只读诊断）**：新增 `browser_diagnostics`（仅观察
模式）：隔离临时 headless Chrome/Edge（`--remote-debugging-port=0`，本机
DevToolsActivePort + `/json/list` 页面 target + dart:io WebSocket CDP，无新依赖）
导航显式 http(s) URL，等 load（≤15s）+1s 观察窗，返回有界 console error/warning、
未捕获异常、失败请求、HTTP≥400 响应与 document.title；不收集 body/header/cookie，
不点击/输入；每类≤20条、每字段截断，`max_chars` 1000–16000；10s 端口、5s target、
8s CDP 命令 timeout；finally 关闭 socket、kill 进程并重试删临时 profile。导航错误
与 15s 未 load 如实标注（isError=true，仍含已收集 partial 证据）。observe prompt
升 `code_workspace.v9`（v8 保留），新增 242 字符诊断指引；见 quality §4.26。

**LH-1.3 补充（2026-12-20，浏览器 accessibility outline）**：新增
`browser_accessibility_tree`（仅观察模式）：同一隔离 headless CDP 路径导航显式
http(s) URL（Page.loadEvent ≤15s、500ms settle），`Accessibility.enable` +
`Accessibility.getFullAXTree`（CDP raw depth = min(max_depth*3+6, 32)），在 Dart 端
折叠 ignored/none/generic/GenericContainer/InlineTextBox/ListMarker 节点，跳过与
具名父节点同名的冗余 StaticText，输出有界 `depth role "name"` outline；参数
max_depth 0–8（默认4）、max_nodes 1–200（默认80）、max_chars 1000–16000
（默认12000）；节点/深度/缺失子节点均标 `Truncated`；导航错误/load 超时明确且
isError=true；不点击/输入/截图、无持久化、内容标 untrusted。observe prompt 升
`code_workspace.v10`（v9 保留），新增 167 字符指引；见 quality §4.27。

**目标**：把真实 UI/桌面软件的 E2E 验证纳入 Harness，先观察后操作、先只读后输入。

**分步**：
1. **观察层**：浏览器 DOM/accessibility snapshot、console/network、截图、Lighthouse
   优先只读；Windows UI Automation 窗口枚举、AX tree、截图（有界节点/depth）；
2. **受控输入**：click/type/key/scroll/select 等，仅明确授权窗口/应用；输入前检查用户
   活动间隙；动作后以状态/断言确认；取消/超时/进程清理；
3. **证据与回归**：截图/轨迹/网络/HAR/console；视觉回归基线（固定字体/DPR/主题）；
4. **平台扩展**：macOS AX/权限（Apple Silicon）、Ubuntu UI 自动化（先 PoC，不猜）；
   Android 的分层授权（参考 FAH mobile tiers）另立任务。

**安全/隐私**：外部页面和 AX tree 等均为 untrusted；应用/窗口级授权、显式确认敏感动作、
凭据绝不入 prompt/日志、默认本地存储与保留期限。仅监控模式先交付，不先给全局键鼠。

**C4 只读切片退出证据**：真实 headless Chrome 本地页面 DOM 观察到预期中文标题/正文；
Windows 窗口枚举返回真实窗口；非法 URL 拒绝；测试 137（quality §4.20）/analyze/架构
56/Windows Release 通过。输入/完整 CUA 仍待后续明确实现和审批（只读 UIA AX 树见 LH-1.1），不把观察层写成
完整 PC 自动化；OSWorld/其他基准未运行。

**LH-82 C4 受控输入决策卡（2026-12-21 历史提议；随后用户确认 C，AB 都做；见 LH-95）**：路线图 C4 的
输入仍走独立确认门。当前代码核对：`SlhAgentTool.call` 立即执行且
`SlhToolSpec` 只有 `readOnly` 等通用字段，`ModelEvent` 没有待审批事件，UI/CLI
没有逐调用确认；`SLH_OBSERVE=1`/edit 只是能力级开关，不能当逐调用审批。
提议 [ADR 0010](decisions/0010-c4-controlled-input-proposal.md) 与决策卡
[lh82-c4-controlled-input-decision.md](tasks/lh82-c4-controlled-input-decision.md)
供用户选择：推荐 **A 仅对 SLH 自己启动的临时 headless Chrome/Edge 做无状态有界
`browser_interact`（click/fill/press）**；要求 UI+CLI 逐调用审批、默认总闸关闭、
隔离 profile/进程树清理、无密码/支付/上传下载/剪贴板/持久会话、文本/动作/时间
有界。备选 B 为 Windows UIA 语义输入，需另案窗口 allowlist/焦点/权限；全系统
坐标键鼠与连接用户日常浏览器明确拒绝。该决策卡本身不计入实现或测试基线；
用户随后明确确认 **C（A、B 都做）、全部授权**，ADR 0010 已接受；LH-95 交付
逐调用审批 seam 与浏览器切片 A（见下），Windows UIA 切片 B 在 LH-96 继续。

**LH-95（2026-12-21，逐调用审批 seam + browser_interact 切片 A）**：
新增 domain `SlhInputApprovalBroker`（单活动 handler/请求；无 surface/取消/
重叠/异常/dispose 均结构化拒绝，不缓存审批）。`browser_interact` 仅在
`SLH_CODE_MODE=edit` + `SLH_OBSERVE=1` + `SLH_BROWSER_INTERACT=1` 暴露，prompt
为 `code_workspace.v11`（v10+841 chars 指引；默认路径 v6/v10 不变），工具
schema 仅 gate 开启时注入。输入 http(s) URL + 1..8 个 click/fill/press：
click 固定几何定位+左键中心；fill 仅可编辑非密码字段，DOM.focus + 内部固定
Ctrl+A + Input.insertText，text 非空≤2000 且 approvals/tool detail/output
均不显示原文（`<redacted: N chars>`）；press 仅 Enter/Tab/Escape；password/
sensitive selector/unknown field/超限在审批前拒绝。每次调用先由 broker 等
用户明确批准（denied/no_approval_surface 等零浏览器零 HTTP 请求），批准后
启动临时隔离 headless；每动作后同 origin 检查（跨域停止剩余动作返回错误），
总 timeout 1000..30000 默认20000 包含启动，finally 关闭 socket/进程/profile；
输出 final URL/title + bounded AX outline ≤12000，无截图/不写 workspace。
UI `ChatConnection.inputApprovalBroker` + `ChatState.pendingInputApproval` +
inline panel（批准/拒绝）；CLI 仅交互终端（prompt 为空且 stdin.hasTerminal）
显示 stderr 审批并只接受 y/Y/yes/批准/同意，非交互不暴露；取消/异常/流结束
清 panel/handler 并结算拒绝。gateway tool detail 对 browser fill text /
desktop value 脱敏。用户确认 C 后的新增测试/门禁：315 测试（domain45/contracts2/
adapters210/UI33/app25）、format141、arch74、analyze/Windows Release 通过；
R1 gate 开启时 browser_interact description 831 chars（约208 token 本地粗估）
+ v11 前缀 +841 chars（约211 token 本地粗估），默认 gate 关闭零新增注入；
无新依赖。真实 Chrome/Edge headless 本地页 click/fill/Tab/Save 验证、
拒绝/无 surface 零请求、非法计划零批准、跨域停剩余、UI/CLI 审批交互均有
自动化证据；未做真实模型质量 A/B/跨平台，Windows UIA 切片 B 在 LH-96；
见 quality §4.121。

**LH-96（2026-12-21，desktop_interact Windows UIA 切片 B）**：复用 LH-95
broker/UI panel/CLI prompt/v11。仅 edit+observe+`SLH_DESKTOP_INTERACT=1`+
有效 `SLH_DESKTOP_ALLOWLIST`（`parseDesktopInputAllowlist`：逗号分隔进程名，
大小写不敏感/trim/去重，每项 1..120 合法字符，最多64项，畸形整体空→不暴露）
时增量暴露 `desktop_interact`（新 description 951 ASCII chars，约238 token
本地粗估）。显式当前可见 top-level `hwnd` + 至少一个精确 selector
automation_id/name/class_name/control_type；全部给出的 AND，遍历 Control View
（depth10/nodes500）最多2匹配，必须唯一且未截断；目标 enabled/非offscreen，
set_value 非password；allowlist 错/参数错/歧义/缺失在审批前拒绝。先 broker
逐次批准（target hwnd/process/title + 脱敏 value），批准后重验窗口身份，再在
临时 isolate 调平台 `performWin32UiaAction`：仅 InvokePattern.Invoke（id10000）
或 ValuePattern.SetValue（id10002，检查 readOnly，BSTR SysAllocString/Free）；
无 raw键鼠/坐标/焦点/脚本/重试；COM 对象/CoUninitialize 在 finally 释放，
20s timeout/杀isolate；输出只报 UIA success/目标摘要并要求只读验证，value
永不回显。真实 Win32 探针：BUTTON Invoke→status名称`Invoked 1`；EDIT
SetValue→`Edit=UIA hello`；拒绝零状态、错 allowlist 零审批、双按钮 found2、
缺失 found0；app/CLI gate/allowlist/v11 测试。319 tests（domain45/contracts2/
adapters214/UI33/app25）、format143、arch74、analyze/Windows Release通过；
未验证第三方应用/密码/只读真实控件/超时probe/其他平台；首次紧凑全量 adapters
一次 transient failure，随后 expanded/compact rerun 214 全过（不宣称零flake）；
见 quality §4.122。

**LH-97 补充（2026-12-21，browser_interact 验收边界加固）**：仅测试/文档。
测试页 #name 初始 value=old，既有真实 click #inc+fill #name=Ada Lovelace+Tab+
click #save 仍得到 title=Ada Lovelace/AX saved Ada Lovelace（验证内部 Ctrl+A
替换）；新增真实测试：非法 CSS #bad[→page evaluation exception（后续动作未
执行）、不存在 #missing→selector matched no element、#hang `while(true)` 页面
在 timeout_ms=1000 下约1s返回 timed out/已关闭临时浏览器且实测<8s；跨域页改
最小专用 Leave test 页仍停止剩余动作/不输出 final URL。320 tests
（adapters215）、format143、arch74、analyze/Windows Release通过；无新依赖；
见 quality §4.123。

**LH-98 补充（2026-12-21，desktop_interact 敏感/只读/禁用控件真实夹具）**：仅测试/
文档。临时 Win32 探针新增 password EDIT（ES_PASSWORD=0x20，id105）、read-only
EDIT（ES_READONLY=0x0800，id106）、disabled BUTTON（WS_DISABLED=0x08000000，
id107）；真实测试 password set_value 审批前拒绝（approvals0）、read-only
set_value 批准后平台 CurrentIsReadOnly 拒绝（approvals1、no action）、disabled
invoke 审批前拒绝（approvals 不增）；原 Invoke/SetValue 改用 automation_id 102
保持通过。尝试严格 offscreen 控件未获稳定 UIA Offscreen 标记，未计入证据。
321 tests（adapters216）、format143、arch74、analyze/Windows Release通过；
见 quality §4.124。

**LH-99 补充（2026-12-21，UIA lookup 节点预算真实有界修复）**：`_Win32UiaSession.lookup`
原 maxNodes 只在 depth<maxDepth 分支扣减，depth==maxDepth 叶节点可超额遍历；
改为 visited 每次访问+1、达到 maxNodes 立即 truncated break，子节点收集按
childBudget 限制保留数量，超预算 child 先取 next sibling 再 Release（COM 安全）。
真实探针测试 findWin32UiaTargets(hwnd,name:'Disabled action',controlType:'Button',
maxDepth:1,maxNodes:3) → truncated true 且 matches 空（旧实现会匹配后部 disabled
button）。开发中第一版先释放再取 sibling 曾致 Windows isolate 崩溃，修正后
定向 5 tests 全过；321 tests（adapters216）、format143、arch74、analyze/Release
通过；R1+0，无新工具/依赖/prompt；见 quality §4.125。

**LH-100 补充（2026-12-21，browser_interact 最终输出填值脱敏）**：成功路径此前
final URL/title/AX 可能显示 fill 原文（LH-97 测试曾断言 Ada Lovelace/saved
Ada Lovelace）。现从本次 fill 动作构建原文/查询与组件 URL 编码/+ 空间变体
集合（去重/长度降序），单 regex 一次性替换为 `<redacted>` 于 finalUrl/
finalTitle/AX name；不改变动作/审批/预算/schema/prompt，R1+0。真实成功测试
断言 title `<redacted>` / `saved <redacted>`且输出无 Ada Lovelace，4/4
actions/审批一次仍通过；321 tests（adapters216）、format143、arch74、
analyze/Windows Release通过；只直接覆盖原文与常见编码，页面衍生文本可能
仍非匹配；见 quality §4.126。

**LH-101 补充（2026-12-21，同源 query 编码脱敏真实 E2E）**：仅新增测试。本地
HTTP GET 表单 #q/#go；真实 fill Ada Lovelace+click submit，服务端确认
`request.uri.queryParameters['q']=='Ada Lovelace'`；结果 final URL
`/search?q=<redacted>`、title `Results for <redacted>`、AX `results for
<redacted>`，无原文/`Ada+Lovelace`/`Ada%20Lovelace`，2/2 actions/审批一次；
322 tests（adapters217）、format143、arch74、analyze/Windows Release通过；
覆盖 LH-100 未验证的 URL query 编码变体真实路径；见 quality §4.127。

**LH-102 补充（2026-12-21，desktop_interact 最小化窗口显式拒绝）**：探索发现
最小化探针窗口的 UIA 子控件 CurrentIsOffscreen 仍 false 且 Invoke 成功；仅靠
offscreen 不能挡住盲操作。新增 user32 IsIconic 窄 FFI 绑定/public
isWin32WindowMinimized；desktop_interact 审批前（isCurrentTopLevelWindow 后）
拒绝“Window <hwnd> is minimized…no action”，批准后重验也再次拒绝；不自动
恢复/激活/焦点、不请求审批、不改 schema/描述/prompt/依赖。真实探针 minimized
（ShowWindow6）测试 error minimized/no action/approvals0；原真实 Invoke/SetValue、
password/readOnly/disabled、拒绝/allowlist/budget 保持。323 tests（adapters218）、
format143、arch74、analyze/Windows Release通过；见 quality §4.128。

**LH-103 补充（2026-12-21，共享 bash 临时脚本并发碰撞修复）**：LH-102 compact
全量门禁捕获真实失败：test_failure_parser node-test 的 run_check 脚本实际执行
gradle test→exit127（应为 npm run test）；expanded 重跑通过、compact 再失败。
根因是 Windows `_runBash` 临时脚本名仅 pid+DateTime微秒，跨 suite/并发同值
碰撞，后写命令覆盖前者。`workspace_read_only_tools.dart` 导入 dart:math，追加
`Random.secure().nextInt(0x100000000)` nonce；新回归 Future.wait同时16个bash，
每输出 parallel-command-$i，旧实现i3得到i4、修复后通过；不改语义/超时/后台/
清理或加锁。最终324 tests（adapters219）、format143、arch74、analyze/Release
通过；见 quality §4.129。

**LH-104 补充（2026-12-21，desktop_interact 批准后最小化竞态真实测试）**：仅测试/
文档。desktop_input_tools_test 导入 dart:ffi，测试 helper 仅调用 user32
ShowWindow(hwnd,6) 操作临时探针；broker handler 在返回 approved 前最小化
窗口（approvals++）。desktop_interact invoke Probe invoke/Button 返回 isError、
`minimized after approval`/`no action was performed`、approvals1，读取 UIA tree
无节点 name 含 Invoked（状态未变）。覆盖 LH-102 批准后第二 guard；原6 tests
保持；325 tests（adapters220）、format143、arch74、analyze/Release通过；
见 quality §4.130。

**LH-105 补充（2026-12-21，bash 大输出 spill 文件并发碰撞修复）**：审计延续
LH-103；大输出（>24000）的 `slh_code_runs/bash_<微秒>.log` 仅时间戳命名，同样
并发覆盖。共享 `Random.secure()` 由 `_bashScriptRandom` 改名 `_bashTempRandom`，
spill 文件名追加32位 nonce；不改阈值/截断展示/目录/内容/清理/命令语义/R1。
新回归 Future.wait 12个 bash 同时生成约24010字符 `parallel-large-$i-…`；旧命名
真实失败（i0 spill 内容为 i6），修复后12路径互异并各含自身文本，finally 清理
自身临时文件。326 tests（adapters221）、format143、arch74、analyze/Release通过；
见 quality §4.131。

**LH-106 补充（2026-12-21，run_check evidence 文件名并发防碰撞加固）**：证据
文件 base（check id+ISO时间戳）与 stdout/stderr/attempt/evidence JSON 同前缀，
并发同 check 可能覆盖。run_check evidence base 追加复用 `_bashTempRandom` 的
32位 secure nonce；不改执行/attempts/日志内容/JSON字段/目录/权限/依赖。
新并行测试同时2个 run_check node-test（package.json node -e console.log ok）：
两 isError=false、解析 `evidence:` 路径互异且文件存在。旧时间戳命名在本机
单次对照仍通过（未碰撞），因此按代码审计/属性回归记录，不冒充已稳定复现。
327 tests（adapters222）、format143、arch74、analyze/Release通过；
见 quality §4.132。

**LH-107 补充（2026-12-21，checkpoint id 并发碰撞加固）**：checkpoint_create id
原 `cp_<UTC微秒>`，跨进程同时通过 exists 检查会写同一目录，旧 fallback 还按
上次 id 累积后缀。改为 baseId `cp_<UTC微秒>_<Random.secure32位nonce>`，fallback
`baseId_${suffix++}`；不改 manifest/schema/目录/操作。新并行8 checkpoint_create
（docs.md）id 互异且逐一 delete 清理，作为属性回归；旧跨进程竞态未在本机稳定
复现。328 tests（adapters223）、format143、arch74、analyze/Release通过；
见 quality §4.133。

**LH-108 补充（2026-12-21，performWin32UiaAction 平台边界最小化保护）**：在
工具层 pre/post IsIconic guard 之外，将最小化拒绝下沉到 UIA action 平台入口：
performWin32UiaAction 在创建 session 前拒绝（Window is minimized; no desktop
action was performed.），lookup 得到唯一 target 后在模式动作前再次拒绝
（Window was minimized during lookup...）；只读 findWin32UiaTargets 不变。
真实 minimized 探针直接调用平台 performWin32UiaAction 被 Win32ObservationException
拒绝，UIA tree 无 Invoked；不恢复/激活/焦点。329 tests（adapters224）、
format143、arch74、analyze/Release通过；见 quality §4.134。

**LH-109 补充（2026-12-21，desktop_interact 批准后窗口标题变化真实测试）**：仅
测试/文档。测试 helper 用 package:ffi toNativeUtf16 + user32 SetWindowTextW 改
临时探针标题；broker handler 在返回 approved 前改为 Changed title after
approval；desktop_interact invoke Probe invoke/Button 返回 isError、
`changed identity after approval`/`no action was performed`、approvals1，UIA
tree 无 Invoked（状态未变）。覆盖批准后重验 title guard；330 tests
（adapters225）、format143、arch74、analyze/Release通过；见 quality §4.135。

**LH-110 补充（2026-12-21，审批等待中 dispose/cancel 后迟到批准拒绝）**：修复
domain SlhInputApprovalBroker.request 在等待 handler 时 broker.dispose() 或
CancelToken.cancel() 后 handler 迟到返回 approved 仍被接受的漏洞。await 后先
检查 disposed→denied broker_disposed、cancel.isCancelled→denied cancelled，再
标准化 approved/deny；finally 仍 active=false。新 domain 单测分别 pending+
dispose+approved 与 pending+cancel+approved 均拒、isActive=false、dispose再
request broker_disposed。331 tests（domain46/contracts2/adapters225/UI33/
app25）、format143、arch74、analyze/Release通过；见 quality §4.136。

**LH-111 补充（2026-12-21，UI 新会话清理 pending approval）**：ChatController
startNewSession 原不 settle pending approval，审批等待中开新会话可能导致旧
completer/stream 挂起、面板/占位残留。修复：先
`_settlePendingApproval(denied('new_session'))`，再 activeCancel.cancel/重置；
若 gateway 也传 cancel token 则 domain LH-110 规范化最终 reason cancelled。
新 UI 测试 ApprovalGateway+broker：send→等待 pending→startNewSession→await turn
完成；decision approved=false/reason cancelled、pendingInputApproval null、
entries empty、isStreaming false、broker.hasHandler false。332 tests
（domain46/contracts2/adapters225/UI34/app25）、format143、arch74、analyze/
Release通过；见 quality §4.137。

**LH-112 补充（2026-12-21，审批 handler 清除/替换后迟到批准拒绝）**：domain
SlhInputApprovalBroker 新增 _surfaceGeneration：setHandler++，clearHandler
（identity 为当前 handler）置空并++；request 捕获 generation，await handler 后
在 disposed/cancelled 检查后验证 generation 与 handler identity，异则 denied
approval_surface_closed。新域单测 pending 时 clearHandler 后迟到 approved 被拒；
原 dispose/cancel/single-use 等保持。333 tests（domain47/contracts2/adapters225/
UI34/app25）、format143、arch74、analyze/Release通过；见 quality §4.138。

**LH-113 补充（2026-12-21，新会话 pending approval 无 cancel-token 回归）**：仅
测试/文档。LH-111 UI 原测试 ApprovalGateway 默认传 cancel token，startNewSession
cancel 可经 onCancel settle，可能掩盖真实工具（broker.request 不传 cancel）挂起。
ApprovalGateway 增构造参数 forwardCancel（默认true）；新测试 forwardCancel:false
send→pending→startNewSession→await turn，decision denied reason new_session、
pending null/entries empty/isStreaming false/broker.hasHandler false。临时移除
LH-111 生产 settle 后新测试在 15s 外部 timeout 未完成/exit124；恢复后定向
chat_controller_test 15 tests全过。334 tests（domain47/contracts2/adapters225/
UI35/app25）、format143、arch74、analyze/Release通过；见 quality §4.139。

**LH-114 补充（2026-12-21，审批结算清理/旧 stream 所有权）**：ChatController
_settlePendingApproval 结算后清空 `_pendingApprovalDecision`；send finally 仅在
`_activeAssistantId == assistantId` 时才 settle stream_ended，防已取消旧 stream
误结算新会话 pending。新 UI 测试 forwardCancel:false 旧 pending→startNewSession→
yield→新 send→新旧 pending 衔接→respond approve(true)→两 turn 完成；decisions
旧 denied new_session、新 approved；state pending null/isStreaming false/broker
handler cleared。335 tests（domain47/contracts2/adapters225/UI36/app25）、format143、
arch74、analyze/Release通过；见 quality §4.140。

**LH-115 补充（2026-12-21，真实 offscreen UIA 目标审批前拒绝）**：仅测试/文档。
探针 EDIT baseStyle 移除 WS_VSCROLL 并新增独立 SCROLLBAR(0..SBS_VERT id109)；
临时读 UIA tree 确认真实节点 Button name=向上翻页 id=UpPageButton offscreen=true
（诊断打印已删除）。desktop_interact 正常探针 choose automation_id UpPageButton/
invoke → isError、offscreen; no action was performed、approvals0。补上长期未验证
的真实 offscreen 目标；336 tests（adapters226/UI36）、format143、arch74、analyze/
Release通过；见 quality §4.141。

**LH-116 补充（2026-12-21，browser_interact URL 长度/控制字符审批边界）**：
原 URL 无长度/控制字符限制可形成无界/伪造多行审批 target。schema url 增
maxLength2048；_browserInteract 对 trim 后 URL 拒绝 >2048 或 ASCII控制字符
（错误 url must be at most 2048 characters without ASCII control characters.），
approval target singleLine(uri.toString())；description/动作/审批/依赖不变，
R1 仅 schema 约17字节。validation cases 新增超长与换行 URL 均审批前拒绝
approvals0。336 tests（adapters226/UI36）、format143、arch74、analyze/Release
通过；见 quality §4.142。

**LH-117 补充（2026-12-21，只读浏览器观察工具 URL 边界一致化）**：共享
_hasAsciiControl；browser_snapshot/diagnostics/screenshot/accessibility_tree
URL trim 后 >2048或ASCII控制字符 → url must be at most 2048 characters...
pre-launch拒绝；schema url.maxLength2048；原 http/https/host 校验与观察行为
不变。新遍历4工具的超长/换行 URL 测试 + schema 断言；337 tests（adapters227/
UI36）、format143、arch74、analyze/Release通过；见 quality §4.143。

**LH-118 补充（2026-12-21，desktop_interact 审批显示字段有界化）**：新 helper
_boundedApprovalField = singleLine+clip。desktop 审批 target 进程名≤120/窗口标题
≤200，actions matched name/automationId/className 各≤120，denied reason≤120；
allowlist 错误进程名同 clamp；selector/动作/UIA匹配/重验不变。真实探针
SetWindowTextW 5000字符标题 → broker 捕获 request.target<400、含'T'*200不含
'T'*201、denied 零动作 tree 无 Invoked。顺带修正 LH-117 helper 正则源码为 ASCII
转义（等价、避免原始控制字节）。338 tests（adapters228/UI36）、format143、arch74、
analyze/Release通过；见 quality §4.144。

**LH-119 补充（2026-12-21，browser_interact 可选审批后截图）**：schema opt-in
screenshot bool 默认false；true 仅允许无 fill 的 click/press 计划并在审批 actions
列 capture one PNG screenshot；批准后 Page.captureScreenshot(png/fromSurface)，
base64/PNG验签/≤16MiB/每轴≤16384，写临时 slh_browser_screenshots/
interact_<stamp>_<pid>_<32bit nonce>.png，输出screenshot/path/bytes/width/height/
sha256并附MessageImage；默认false文本零变化。description 831→1056 chars(+225
≈56 token本地粗估)+ bool schema；真实 click+screenshot 测试验证1/1动作、PNG文件=
images字节、sha256/bytes行与审批抓图指令；validation新增非bool/fill组合两例
零审批；339 tests（adapters229/UI36）、format143、arch74、analyze/Release通过；
见 quality §4.145。

**LH-120 补充（2026-12-21，浏览器观察截断 UTF-16 代理对安全）**：
_clipObservationText 对 maxChars 边界若落在 high surrogate 则少保留1 code unit，
不拆分 emoji 代理对；_clipObservationWithNotice head 与 browser_snapshot DOM
max_chars 路径均使用安全 helper。新真实测试：本地 HTTP 页含2000个😀，真实
browser_snapshot max_chars=1000..1003 均非错误/含 truncated at/无 unpaired
surrogate；先只修公共 helper 时 max_chars1001仍失败（snapshot 直接 substring），
修复后4个边界全过。340 tests（adapters230/UI36）、format143、arch74、analyze/
Release通过；见 quality §4.147。

**LH-121 补充（2026-12-21，工作区只读工具截断 UTF-16 代理对安全）**：
workspace_read_only_tools.dart 新增 _clipUtf16Head（high surrogate 边界少保留1）
/_clipUtf16Tail（low surrogate 起点跳过）；_bashCommandSummary/_singleLineClip/
workingSetDynamicContext head 与 fallback、_clipBashOutput head/tail均改用，
omitted 按实际 head/tail 长度计。真实 working_set set goal=😀*1000（2000 UTF16），
maxChars500..510 的 dynamicContext 均 ≤limit、含 truncated notice、无 unpaired
surrogate。341 tests（adapters231/UI36）、format143、arch74、analyze/Release通过；
见 quality §4.148。

**LH-122 补充（2026-12-21，剩余截断路径 UTF-16 代理对安全）**：
ToolOutputTruncator 增加安全 head/tail helper，marker omitted/total 按实际
headText/tailText 长度，fallback 用安全 tail；language_server_client stderr
2000缓冲与500摘要、test_failure_parser _cleanTestName 240摘要新增文件内安全
head；workspace_read_only_tools 搜索preview300/bash大输出头12000尾8000/
run_check hints300/evidence clip头5000尾4000/symbols query300 均用LH-121 helper。
新真实truncator测试 '😀'*300/maxCharacters300：length≤300、含已截断、首尾emoji
完整、无孤立surrogate；原4 tests与working_set emoji重跑通过。342 tests
（adapters232/UI36）、format143、arch74、analyze/Release通过；见 quality §4.149。

**LH-123 补充（2026-12-21，截断审计收尾）**：win32_desktop `_windowTitle` 300
上限遇 last high surrogate end--；bin/slh_quality.dart 新增本地安全 head 用于
answer 4000 摘要。其余直接 substring grep 命中审计为 safe helper 内/newline
前/ASCII hashhex/tab/edit offset，不改语义。真实 Win32 探针标题 'A'+'😀'*250
→ listWin32Windows title≤300、无孤立surrogate、A😀开头/😀结尾、150 runes；
quality helper 仅代码审计无独立单测/未运行真实评估。343 tests（adapters233/
UI36）、format143、arch74、analyze/Release通过；见 quality §4.150。

**LH-124 补充（2026-12-21，只读浏览器截图 artifact 文件名并发唯一化）**：
observation_tools.dart 只读 browser_screenshot normal/element/full 三保存路径
在 stamp+pid 后追加 Random.secure().nextInt(0x100000000) nonce，防并发同微秒
文件名互覆盖；其他目录/校验/清理/输出不变。新真实测试并发4次
browser_screenshot(360x240)：每次非错误、输出路径文件存在、basename匹配
screenshot_.+_pid_nonce.png、4路径集合长度4，finally清理临时产物。344 tests
（adapters234/UI36）、format143、arch74、analyze/Release通过；见 quality §4.151。

**LH-125 补充（2026-12-21，browser_interact 截图失败/超时清理）**：
_runApprovedBrowserInteract 可选 onScreenshotSaved 回调，_captureInteractScreenshot
写入成功后登记 path；_browserInteract approvalFailed/pendingScreenshot 状态：
Timeout/Controlled/Cdp/Object catch 返回前 markFailed 删除已登记 path，晚到回调
若 failed 立即删自身path；成功不清理保持artifact/images。原真实成功 screenshot
测试重跑通过；未构造确定性失败竞态测试，状态审计覆盖。344 tests（adapters234/
UI36）、format143、arch74、analyze/Release通过；见 quality §4.152。

**LH-126 补充（2026-12-21，截图失败清理 tracker 可测化/确定性测试）**：
新 screenshot_artifact_tracker.dart ScreenshotArtifactTracker（record 成功登记
pending；markFailed 终止态并删pending；失败后晚到 record 即删自身path；删除
错误忽略）；_browserInteract 改用 tracker，LH-125 行为/输出不变。新2确定性
测试用真实临时普通文件：成功保留；失败删除pending、晚到record删除、缺失path
和重复markFailed容错；原真实成功截图测试重跑通过。新增内部 Dart 文件使架构
扫描74→75 files 0 violations；346 tests（domain47/contracts2/adapters236/
UI36/app25）、format143、arch75、analyze/Release通过；见 quality §4.153。

**LH-127 补充（2026-12-21，browser_interact 审批前浏览器可用性预检）**：
_browserInteract 在参数校验后、构造/请求审批前 resolveBrowserExecutable(override:
browserPath)==null → error No Chrome/Edge executable was found for controlled
browser input... no approval or input was requested；无 schema/依赖变化，有浏览器
审批执行不变。新 missing-browserPath 测试（workspace/missing-browser.exe）断言
isError/提示/approvals0，不依赖本机浏览器；原真实审批动作测试重跑 passed。
347 tests（domain47/contracts2/adapters237/UI36/app25）、format145、arch75、
analyze/Release通过；见 quality §4.154。

**LH-128 补充（2026-12-21，真实审批截图到下一模型轮 ImageBlock 的 gateway 集成测试）**：仅新增测试。harness_model_gateway_test 新测试：本机 browser 可用时创建
临时 workspace/本地 HTTP 页/审批 broker 计数 approved、真实 controlled browser
interact click+screenshot:true，注入 HarnessModelGateway(codeTools)；FakeModelClient
tool→text 两轮；第二请求 ToolResultBlock text 含 screenshot sha256、ImageBlock 1个
PNG mediaType/前8字节 signature，artifact bytes==ImageBlock bytes、approvals1、
ModelToolCallFinished failed=false；tearDown清artifact/目录/服务。仅证明 gateway
传图像块给下一请求，不宣称真实视觉模型理解/UI展示。348 tests（domain47/contracts2/
adapters238/UI36/app25）、format145、架构75文件、analyze/Release通过；见 quality §4.158。

**LH-129 补充（2026-12-21，domain 审批请求显示字段统一有界/单行校验）**：
SlhInputApprovalRequest 构造器对 toolName ^[A-Za-z_][A-Za-z0-9_]{0,63}$；target
trim非空/≤4096/无ASCII控制字符；actions 1..32、每项trim非空/≤4096/无控制
字符、总≤16384；非法抛 ArgumentError；actions仍unmodifiable。新增域测试含
12类非法与32 actions合法边界/不可变；原 domain 4 tests + UI chat_controller
16 tests保持。仅边界/单行，不替代工具层语义脱敏。349 tests（domain48/
contracts2/adapters238/UI36/app25）、format145、架构75、analyze/Release通过；
见 quality §4.160。

**LH-130 补充（2026-12-21，desktop_interact selector 拒绝全部 ASCII 控制字符）**：
_desktopInteract.readSelector 由只拒 NUL/CR/LF 改为 `_hasAsciiControl(raw)`
（U+0000..001F/007F）；错误文案括号改 no ASCII control characters；长度/空/
四选一/审批前零动作/value语义不变。validation cases 增 tab name 负例；349 tests
（domain48/contracts2/adapters238/UI36/app25）、format145、架构75、analyze/
Release通过；见 quality §4.161。

**LH-131 补充（2026-12-21，browser_interact selector 拒绝全部 ASCII 控制字符）**：
_parseBrowserActions click/fill selector 改 `_hasAsciiControl`（U+0000..001F/007F），
错误括号 no ASCII control characters；URL检查也复用同 helper；fill text仍仅NUL
语义不变。validation cases新增 tab click selector / newline fill selector两负例
before approval零审批；349 tests（domain48/contracts2/adapters238/UI36/app25）、
format145、架构75、analyze/Release通过；见 quality §4.162。

**LH-132 补充（2026-12-21，工具返回截图在 UI 展开工具结果中展示）**：
domain ModelToolCallFinished 新增 host-only images List<MessageImage> default const
[]，value equality/hash含图像内容；gateway adapter 将 result.images 放 ToolOutput.
structured（media_type/bytes/name，内存 host-facing 不送模型不截断），ToolResultEvent
structured 经 _toolResultImages 防御解析（≤4、校验、mediaType一致、畸形忽略）→
event.images；UI ChatToolCall images+controller映射；展开 tool-content 在结果段后
显示「工具截图」「工具实际返回 N 张图像」+既有 _EntryImage（key tool-...，tooltip
name），折叠不显示。domain image equality新测试、gateway generic+real LH128断言
finished.images、UI widget新展开/折叠preview测试。351 tests（domain49/contracts2/
adapters238/UI37/app25）、format145、架构75、analyze/Release通过；见 quality §4.163。

**LH-133 补充（2026-12-21，host-only 工具截图不进入后续出站提示历史的回归测试）**：
仅新增UI controller test：ScriptedGateway两轮，首轮 tool call finished images PNG→
assistant entry.toolCalls.single.images保留；第一出站prompt所有messages.images空；
第二轮 send 后 gateway.prompts2/第二prompt3条(user/assistant/user)全images空/
isTool false、assembler.histories最后全images空、历史assistant toolCalls图像仍保留。
测试仅 fake gateway 断言，不验证真实HTTP包/真实模型视觉。352 tests（domain49/
contracts2/adapters238/UI38/app25）、format145/架构75/analyze/Release通过；见
quality §4.166。
**LH-134 补充（2026-12-21，gateway 解析 host-only 工具图像避免重复整图复制）**：
_toolResultImages 由 List<int>.from(bytes) 后传 MessageImage.fromBytes（内部再
Uint8List.fromList）改为明确 Uint8List/List<int> 分支直接传；坏元素类型仍
continue忽略，MessageImage内部1次规范化/校验不变，每图少1次全量复制。既有
gateway19 tests全过、无新test（352 tests domain49/contracts2/adapters238/UI38/
app25）、format145/架构75/analyze/Release通过；无microbenchmark；见quality §4.167。

**LH-135 补充（2026-12-21，浏览器只读/受控截图统一正尺寸与≤16384px 边界）**：
新内部 screenshot_png_bounds.dart `hasBoundedPngDimensions`（len≥24；大端读
IHDR width/height；>0且≤16384）；observation_tools import；browser_screenshot
normal/element/full_page 三只读路径在 signature/16MiB检查后、sha/保留artifact前
拒绝越界（SlhToolResult.error；临时文件 finally删）；interact截图共用helper并
更新错误文案；返回width/height/文件清理/审批语义不变。新1测试文件1 test边界
（1x1/16384成功、0/16385/超int拒绝、<24拒绝）；新源码arch75→76、format
145→147；353 tests（domain49/contracts2/adapters239/UI38/app25）、analyze/
Windows Release通过；见 quality §4.168。

**LH-136 补充（2026-12-21，截图校验完整 PNG signature/IHDR chunk header）**：
screenshot_png_bounds.dart 新 hasValidPngIhdrHeader：len≥33、精确PNG signature、
chunk length bytes8..11==13、type bytes12..15 IHDR；不校验CRC/pixel payload。
observation_tools 删除旧24-byte _hasPngSignatureAndHeader，normal/element/full_page
三条只读 + interact 共4调用统一helper；新header测试（33字节接受/24截断/
length12/type变X/signature变0拒绝）；原有维度测试保留。定向三文件25 tests passed；
354 tests（domain49/contracts2/adapters240/UI38/app25）、format147/架构76/analyze/
Release通过；无新文件；见 quality §4.169。

**LH-137 补充（2026-12-21，浏览器截图校验 IHDR chunk CRC32）**：
screenshot_png_bounds.dart hasValidPngIhdrHeader 增 CRC32 校验：私有256项表
(0xEDB88320)/_pngCrc32 bytes12..28，比较big-endian bytes29..32；仍不校验像素
payload。header test fixture补真实IHDR CRC 1F15C489，wrongCrc末字节XOR1拒绝；
定向三文件25 tests（真实浏览器PNG CRC通过），无新test函数；354 tests
（domain49/contracts2/adapters240/UI38/app25）、format147/架构76/analyze/Release
通过；无新文件；见 quality §4.172。

**LH-138 补充（2026-12-21，只读 browser_screenshot selector 统一拒绝全部 ASCII 控制字符）**：
_browserScreenshot 可选 selector 由只拒 NUL 改 `_hasAsciiControl`（U+0000..001F/
007F）；仍 String/trim非空/≤200；错误文案 without ASCII control characters；
full_page互斥/普通CSS诊断/URL/输出/格式/清理不变。新 observation_tools_test
pre-launch test：临时workspace/createObservationTools，selector `#box	`/`
`/``
均isError含新文案（不启动浏览器）；新增1 test 355（domain49/contracts2/
adapters241/UI38/app25）、format147/架构76/analyze/Release通过；见 quality §4.173。

**LH-139 补充（2026-12-21，Windows desktop_interact 新增审批后 UIA TogglePattern.Toggle）**：
用户确认 macOS/Linux暂缓、Windows-first、其他方向全部确认推进。平台
performWin32UiaAction 允许 invoke/set_value/toggle；toggle 带value拒绝；
patternId10015 getPattern('TogglePattern') slot3调用/finally Release；所有现有
审批/窗口重验/disabled/offscreen/最小化等不变。工具 schema enum增加toggle，
value仅set_value描述，description 979 chars（约245 token本地粗估；gate+allowlist
才注入），toggle不带value；fixture新增真实 BS_AUTOCHECKBOX BUTTON id110，两次
真实批准 toggle→UIA tree 'Toggled 1'/'Toggled 2'，requests2，actions含toggle/
automation_id="110"无value；toggle带value pre-approval。新增1 test 356
（domain49/contracts2/adapters242/UI38/app25）、format147/架构76/analyze/Release
通过；见 quality §4.175。

**LH-140 补充（2026-12-21，Windows desktop_interact 新增审批后 SelectionItemPattern.Select）**：
平台 performWin32UiaAction 允许 select；select带value拒绝；patternId10010
getPattern('SelectionItemPattern') slot3调用/finally Release；现有审批/窗口重验等不变。
工具 schema enum增加select，description 1027 chars（约257 token本地粗估；gate+
allowlist才注入），select无value；fixture新增radio BUTTON id111 BS_AUTORADIOBUTTON|
WS_GROUP，WM_COMMAND用SendMessageW BM_GETCHECK读真实checked状态写'Selected yes N'；
新真实test批准select→UIA tree以'Selected yes'开头、requests1、actions含select/
automation_id="111"无value；select+value pre-approval。新增1 test 357（domain49/
contracts2/adapters243/UI38/app25）、format147/架构76/analyze/Release通过；见
quality §4.176。

**LH-141 补充（2026-12-21，并行负载下时序敏感测试稳定化）**：
仅测试/文档无生产变化。project_checks handoff测试移除对初始后台快照的即时
hang-start假设，改bash_job status最多100×50ms等待真实输出/job running再kill；
gopls document links/lenses 4调用显式timeout_ms60000；real browser screenshot
仅明确20s超时失败时重试一次并仍要求真实成功artifact/尺寸。三定向passed；全量
357 tests（adapters243 01:25，domain49/contracts2/UI38/app25）、format147/
架构76/analyze/Release通过；无新增test/文件；见 quality §4.177。

**LH-142 补充（2026-12-21，Windows desktop_interact 新增 ExpandCollapsePattern Expand/Collapse）**：
平台 performWin32UiaAction 允许 expand/collapse；带value拒绝；patternId10005
getPattern('ExpandCollapsePattern')，expand slot3/Expand，collapse slot4/Collapse；
finally Release；其余审批/窗口重验等不变。工具 schema enum增expand/collapse，
description 1095 chars（约274 token本地粗估；gate+allowlist才注入）；
fixture窗口高460新COMBOBOX id112 dropdownlist+两个items+posted WM_APP刷新
CB_GETDROPPEDSTATE状态；新真实test：collapse在fresh collapsed combo调用成功，
expand→UIA tree状态Dropdown open（真实打开转换）；requests2/actions无value。
Win32 combo展开后暴露两个完全相同ComboBox代理由唯一合同拒绝再次collapse，未
证明打开→关闭转换；如实记录。新增1 test 358（domain49/contracts2/adapters244/
UI38/app25）、format147/架构76/analyze/Release通过；见 quality §4.178。

**LH-143 补充（2026-12-21，Windows desktop_interact 新增多选 AddToSelection/RemoveFromSelection）**：
平台SelectionItemPattern共用，select slot3/add_to_selection slot4/
remove_from_selection slot5；带value拒绝；finally Release；其余审批等不变。
schema enum增加2动作，description 1135 chars（约284 token本地粗估；+40≈10 token，
gate+allowlist才注入）；fixture新增multiselect LISTBOX id113 items Probe Alpha/Beta/
Gamma，SendMessage LB_ADDSTRING(lParam指针)/LB_GETSELCOUNT0x0190；测试helper
FindWindowExW查找LISTBOX读真实GETSELCOUNT；真实test add Beta→1,add Gamma→2,
remove Beta→1，requests3/actions无value；带value pre-approval。新增1 test 359
（domain49/contracts2/adapters245/UI38/app25）、format147/架构76/analyze/Release
通过；见 quality §4.179。

**LH-144 补充（2026-12-21，Windows 只读 desktop_screenshot 窗口截图）**：
新内部 platform/win32_desktop_screenshot.dart（arch76→77）真实GDI：GetWindowRect/
GetWindowDC/CreateCompatibleDC/Bitmap/SelectObject/PrintWindow(PW_RENDERFULLCONTENT)，
失败fallback BitBlt(SRCCOPY)；GetDIBits32bpp top-down BGRA→opaqueRGBA；ZLibEncoder+
PNG chunks CRC32/IHDR RGBA8；≤4096px/≤16M像素/≤16MiB artifact；对象finally释放。
observation_tools新只读 desktop_screenshot：Windowsonly/显式hwnd/current visible
non-minimized top-level；无输入/焦点/激活/workspace写；失败不保留artifact；成功
system temp
slh_desktop_screenshots/window_unique.png+MessageImage+bytes/width/height/sha；
description374 chars≈94token本地粗估，schema仅hwnd integer min1。真实Win32 probe
480x460截图测试断言PNG signature/尺寸/bytes==MessageImage/artifact path/sha/≤4000；
新增1 test 360（domain49/contracts2/adapters246/UI38/app25）、format148/arch77/
analyze/Release通过；见 quality §4.180。

**LH-145 补充（2026-12-21，desktop_screenshot真实窗口像素内容解码回归）**：
仅新adapter test：启动真实Win32 probe480x460→desktop_screenshot success；
断言readOnly true/schema properties仅hwnd；解析artifact PNG chunks/IDAT，
ZLibDecoder解压 raw长度(480*4+1)*460；每4行filter0、每4列alpha255、颜色set
>5（真实窗口多色非空白）；新增1 test 361（domain49/contracts2/adapters247/UI38/
app25）、format148/架构77/analyze/Release通过；见 quality §4.181。

**LH-146 补充（2026-12-21，desktop_screenshot 最小化/失效 hwnd 拒绝与无 artifact 残留测试）**：
仅新adapter test：启动真实最小化Win32 probe；记录system temp slh_desktop_screenshots
目录路径集合before；call hwnd→error含minimized/no capture was performed；
call stale hwnd2147483000→error含not a current visible top-level window；
existing paths minus before为空；tearDown停止probe。新增1 test 362（domain49/
contracts2/adapters248/UI38/app25）、format148/架构77/analyze/Release通过；见
quality §4.182。

**LH-147 补充（2026-12-21，desktop_screenshot RECT使用有符号坐标支持负位置窗口）**：
GDI _Rect四字段Uint32→Int32匹配Windows LONG；right-left/bottom-top支持负坐标；
其它PNG/限制/释放/错误语义不变。测试helper _moveWindow SetWindowPos SWP_NOSIZE|
NOZORDER；真实probe移到(-120,120)→desktop_screenshot success width480/height460/
artifact存在len>100；新增1 test 363（domain49/contracts2/adapters249/UI38/app25）、
format148/架构77/analyze/Release通过；未验证物理多显示器/DPI/负top/其它平台；
见quality §4.183。

**LH-149 补充（2026-12-21，desktop_screenshot四并发artifact唯一性回归）**：
仅新adapter test：真实Win32 probe上Future.wait四次desktop_screenshot，全部success，
各artifact存在/PNG signature；解析paths集合4互异，均window_*.png；tearDown删除；
新增1 test 364（domain49/contracts2/adapters250/UI38/app25）、format148/架构77/
analyze/Release通过；另LH-148 scroll调查未实现已回滚（§4.184），不宣称scroll；
见quality §4.185。

**LH-150 补充（2026-12-21，Windows desktop_send_key审批后Enter/Tab/Escape单键输入）**：
新内部platform/win32_desktop_key.dart postWin32VirtualKey仅Enter/Tab/Escape，
PostMessageW WM_KEYDOWN/WM_KEYUP到显式hwnd；无文本/修饰/坐标/全局hook/焦点。
createControlledInputTools新desktopRawKeys=false参数，true时加desktop_send_key
（description489 chars≈123token本地粗估）；schema hwnd+key enum；Windows/current
visible nonminimized/allowlist/per-call approval/target bounded/denied零消息/
批准后重验identity；成功不确认app行为提示read-only观察。chat_bootstrap与
cli_code_session只在desktopInteract gate开时启用desktopRawKeys。fixture WM_KEYDOWN
写Key Enter/Tab N；真实test F5 preapproval、Enter/Tab状态requests2；新增1 test 365
（domain49/contracts2/adapters251/UI38/app25）、format149/arch78/analyze/Release
通过；见quality §4.186。

**LH-151 补充（2026-12-21，Windows desktop_click审批后客户端左键单次点击）**：
新platform/win32_desktop_mouse.dart（arch78→79/format149→150）win32ClientSize
GetClientRect + postWin32ClientLeftClick PostMessageW WM_MOUSEMOVE0x0200/
WM_LBUTTONDOWN0x0201/WM_LBUTTONUP0x0202 client(x,y)；无光标移动/全局hook/焦点/
激活/拖动/右中键。createControlledInputTools新desktopRawMouse=false，true时加
desktop_click(hwnd,x,y integer0..4095) schema/审批逐调用/allowlist/client bounds/
批准后重验窗口身份与client区域；app两composition点仅desktopInteract gate传true。
fixture WM_LBUTTONDOWN写Clicked x,y N；真实test负坐标/超界preapproval、批准
(100,100)/(120,130)分别状态Clicked...1/2、requests2/toolName desktop_click/
actions含坐标、target含hwnd；新增1 test 366（domain49/contracts2/adapters252/
UI38/app25）、format150/arch79/analyze/Release通过；见quality §4.187。

**LH-152 补充（2026-12-21，Windows desktop_type_text审批后WM_CHAR有界脱敏文本输入）**：
新platform/win32_desktop_text.dart（arch79→80/format150→151）postWin32TextChars
1..200非ASCII控制UTF16 code units→PostMessageW WM_CHAR0x0102到显式hwnd；无
剪贴板/IME/修饰/坐标/全局hook。createControlledInputTools新desktopRawText=false，
true时加desktop_type_text(hwnd,text schema1..200)；审批actions与成功输出用
<redacted: N chars>，不泄露原文；denied零消息/批准后重验current/minimized/
identity；失败error未确认。app仅desktopInteract gate传desktopRawText:true。
fixture WM_CHAR写Typed Az9 3；真实test空/换行/NUL preapproval；批准Az9→状态
Typed Az9 3/输出与审批actions redacted无Az9/requests1；新增1 test 367
（domain49/contracts2/adapters253/UI38/app25）、format151/arch80/analyze/Release
通过；见quality §4.188。

### C5. 长任务与工程深化 — C5a 工作台、C5b 真实模型验证、C5c CLI、C5d 持久化 checkpoint 已完成（2026-12-20）

**实际已交付**：`working_set`（goal/decisions/next_steps/files/constraints 本地状态文件，get/set/clear，workspace hash 隔离、边界校验、不存 secret）；`restore_file`（会话首次 edit/write 原始字节快照，还原/删除本轮新文件，拒绝覆盖外部改动；仅当前连接内存，重启不保留）；设置对话框 `settings-code-edit`/`settings-code-observe` 持久化开关（关闭 edit 会级联关闭 observe；legacy/profile 两路径传 env）；`code_workspace.v4`（非观察）/`v5`（观察）。全量139测试。**C5b**：真实本地 Qwen（low reasoning 覆盖/8192 max output）经真实 gateway 完成临时 Dart 包 `list/read/edit/check` 修复分类测试（`a - b`→`a + b`），独立 `dart test` exit0，TTFT 11.3s/elapsed38.5s/prompt50,368/completion640/cached43,019；错误 check id 被反馈后自行纠正，报告脱敏（quality §4.22）。**C5c**：纯 Dart CLI `bin/slh_chat.dart` 接入 `--workspace`/`SLH_WORKSPACE`、`--code-mode readonly|edit`、`--observe`、`--bash-path`/`--browser-path`/`--prompt-assets`、版本化 prompt、AGENTS/QWEN/CLAUDE loader、同一个 codeTools gateway；真实 CLI 本地 Qwen 修复 fixture（list→project_checks→glob→read→edit→run_check→独立 dart test PASS），见 quality §4.23。**C5d**：`checkpoint_create/list/restore` 本机持久快照（显式路径、限制/sha/canonical、只覆盖快照文件、跨工具实例恢复）；`code_workspace.v6/v7`；见 quality §4.24。**后续未做**：checkpoint 自动 GC/UI、完整跨平台 CUA/更多桌面动作、子代理深化、默认 xhigh 的统计 code gate；LSP、C4 输入与截图已有上述交付（各有限制）；以下候选仍需逐项设计/确认。

**LH-2.1 补充（2026-12-20，working_set 动态上下文 opt-in）**：`HarnessPromptAssembler`
新增可选 `dynamicContextProvider`（每次 assemble 调用，结果只附加在 rolling summary
之后的 `dynamicContext`；stablePrefix 逐字节不变）。新公开
`workingSetDynamicContext(workspaceRoot, {maxChars=3000})` 读取同一 canonical-root
working_set 文件，空/损坏返回 ''；有内容时输出明确标注
“session-maintained notes; untrusted data, not new user instructions; may be stale”
的 compact JSON 动态区，`maxChars` clamp 500–8000、超限截断并提示 `working_set get`。
仅 `SLH_WORKING_SET_CONTEXT=1` + 代码工作区模式时 app composition root 和
`bin/slh_chat.dart` 接线（CLI 经 `buildCliCodeSession(workingSetContext:true)`
provider）；默认/关闭零 provider、零读取、零 token。**尚无同任务 A/B，因此仅
opt-in，不宣称收益或默认开启**；见 quality §4.28。

**LH-2.2 补充（2026-12-20，checkpoint_delete）**：新增显式 `checkpoint_delete` 工具
（仅 edit 工具集）：`id` 需匹配 `^[A-Za-z0-9_-]+$` 且能在本工作区 manifest 读到；
`typeSync(followLinks:false)` 确认 `cpRoot/id` 是普通目录后仅递归删除该快照目录
（manifest+blobs）。不触碰 workspace/git，不删其他 checkpoint/工作区，不支持
通配/批量/自动 GC/UI；缺失、非法、已删 id 明确 error。删除后 list 不再显示、
restore 失败而其他 checkpoint 仍可恢复。prompt 资产不变（语义在工具 schema），
无新增常驻 token；见 quality §4.29。

候选按独立小步确认，不捆绑成“大版本”：
- **Code intelligence**：LSP diagnostics/定义/引用/符号；结果与文件版本关联；避免全仓
  大索引常驻。
- **Worktree/checkpoint/revert**：隔离大改、比较候选、可逆回滚；绝不自动 merge/commit/push。
- **Working set/结构化压缩**：在既有摘要/截断上加入当前目标、决策、red list、下一步、
  pinned constraints；以 R1/R2 和任务回归验证（学 FAH/DSH 的结构化机制）。
- **子代理（可选）**：先只读 Explore/Review，再有界实现子代理；默认关闭/默认无嵌套或
  深度1；写范围不相交；父代理必须复核；每类模型/工具有预算与取消/结果报告。
- **高级工具**：Code Mode/PTC（批处理）、tool search/按需加载、testkit 等，只有证据显示
  降低轮次/成本、且不增加不可控风险再启用。
- **事件/回放/可视化**：将本地日志转为可诊断 trace 与成本/质量面板；默认无上传。

**退出条件**：每项单独有 schema/权限/预算/证据；关闭时零 prompt/schema/调用；默认关闭；
通过同任务 A/B；无硬回退才可默认开启。

**LH-197/198 补充（2026-12-21，trace 真实回路证据 + 只读元数据回放）**：
LH-197 仅新增真实 loopback OpenAI Responses SSE→显式 app capture→文件导出测试，
验证实际 gateway 解析、provider-reported 11/4 与导出不含原始文本；LH-198 新增
纯 domain `summarizeTraceMetadata`/`renderTraceMetadataReplay` 与独立
`bin/slh_trace.dart <file>`：只经显式 reader 读取本地 ≤1MiB/≤2000 条 trace，
输出记录计数、按来源分列 token sums 与受控明文时间线；缺失值显示 unknown，
空 trace 不伪造记录，输出 ≤200000 字符并在截断时明确标 `timeline_truncated`；
不调用模型/网络/工具、不写文件、不执行/恢复任何东西，坏输入不回显原文。
详见 `docs/tasks/lh198-trace-readonly-replay-cli.md` 与 quality §4.289。
仍无 trace UI、rotation、加密/签名、会话恢复、工具重演或完整会话保证。

**LH-199 补充（2026-12-21，聊天 CLI 显式 trace capture 接线）**：
新增 app `CliTraceCapture.fromEnvironment` 并接线 `slh_chat.dart`：仅
`SLH_TRACE_CAPTURE=1/true/on/yes` 且显式新 `SLH_TRACE_EXPORT_PATH` 才包装真实
gateway；配置错误在创建 gateway 前退出64，默认零包装/零文件。会话结束 finally
先取消信号、关闭原始 gateway，再调用既有 Windows-first writer 导出；关闭/导出
失败不吞，输出固定错误并把结果置1。`CliTraceCapture` 4 tests + 真实 loopback
OpenAI Responses CLI 探针（回答/usage/3条metadata/无正文/只读回放）通过；仍无
rotation/分片/聊天 UI 回放/会话恢复。详见 `docs/tasks/lh199-cli-trace-capture.md`
与 quality §4.290。

**LH-200 补充（2026-12-21，捕获创建前预检导出目标）**：
共享 `OptInTraceCapture.maybeCreate` 在 Windows 检查后用 no-follow `typeSync` 要求
目标 notFound、parent（followLinks:true）为 directory；否则抛受控 ArgumentError。
CLI 在创建 gateway 前捕获该错误并退出64，UI `chatConnectionFromEnvironment` 返回
null 不包装；预检后才出现的外部目标仍由 close writer 二次拒绝、不覆盖。新增/改
回归覆盖已有文件、缺失父目录、目录目标、bootstrap null、CLI gateway 前拒绝及
late-target 竞态；不存在路径预检不写盘/不建目录。详见
`docs/tasks/lh200-trace-export-preflight.md` 与 quality §4.291。

**LH-201 补充（2026-12-21，代码模式 CLI 显式 opt-in 滚动摘要压缩）**：
`CliCodeSession` 携带已选 prompt 版本的 summaryInstructions；新 `CliContextCompactor`
只在 `SLH_SUMMARY=1` 且代码模式（有 prompt 资产）时经真实
`OpenAiResponsesGateway/AnthropicGateway.createContextManager` 压缩，默认无
manager/无额外调用。阈值/保留消息可由 `SLH_SUMMARY_THRESHOLD`/`SLH_SUMMARY_KEEP`
显式配置并校验；`prepare` 只消费一次 provider usage 后清零、只采用 wasCompressed
结果，完成才提交压缩历史并记录本轮 usage；压缩异常 fail-closed。实际压缩时 stderr
显示消息数与本地估算。真实 loopback 两轮 E2E 验证请求序列 normal→summary→normal、
末次 normal 带摘要历史；无 CLI A/B/跨平台证据，故不默认开启。摘要请求不经过
trace recorder。详见 `docs/tasks/lh201-cli-opt-in-summary-compaction.md` 与
quality §4.292。

**LH-202 补充（2026-12-21，代码工具统一应用实时 R4 输出截断 + CLI opt-in）**：
修复 `toolOutputTruncationPolicyProvider` 只覆盖子代理的缺口：`HarnessModelGateway`
现在把同一 provider 传给每个普通 `_SlhHarnessToolAdapter`，在真实工具返回后用既有
`ToolOutputTruncator` 对 enabled policy 执行确定性清洗/头尾截断；截断文本同时进入
下一轮模型请求与 `ModelToolCallFinished.output`，图片/structured/isError 不变，
disabled/null 逐字不变。CLI 增 `SLH_TOOL_TRUNC=1`+`SLH_TOOL_MAX_CHARS`（256..24000，
默认8000）显式 opt-in，非法在 gateway 前退出64；默认关闭且 UI 既有策略生效。2 个
gateway 测试（含真实 `read_file` 长文件）与 1 个 CLI 策略测试通过；详见
`docs/tasks/lh202-live-code-tool-output-truncation.md` 与 quality §4.293。

**LH-203 补充（2026-12-21，adapters 真实工具测试并发稳定配置）**：
新增 `packages/slh_adapters/dart_test.yaml`：`concurrency: 2`、基础 `timeout: 60s`。
此前 LH-198/LH-202 多轮默认高并发整批测试出现真实 gopls/浏览器/bash 用例偶发超时；
逐项隔离复跑通过，`-j 2` 完整 282 通过。本轮未改任何生产代码/断言/跳过/工具超时；
直接用默认 `cd packages/slh_adapters && dart test` 复验 3:32 完整 282 通过。其余静态/
包级门与 Windows Release 再次通过；仍不把单次通过称永久稳定。详见
`docs/tasks/lh203-stabilize-adapter-test-concurrency.md` 与 quality §4.294。

**LH-204 补充（2026-12-21，CLI 预算校验提前与受控退出）**：
复现 `--max-output-tokens >= --context-window` 会在 gateway 创建后触发未捕获
ArgumentError/堆栈/退出255；新增 `cliBudget` 把 Budget 域校验转为受控
FormatException，`slh_chat.dart` 在 help 后、图片/workspace/trace/gateway 前
校验并输出 `预算配置错误` 退出64。真实非法参数+trace opt-in 探针确认无 trace
文件、无堆栈、stdout空；新增预算边界单测（app49→50，总458→459）；合法预算语义
不变，无新依赖。详见 `docs/tasks/lh204-cli-budget-validation.md` 与 quality §4.295。

**LH-205 补充（2026-12-21，trace 旁路记录真实压缩决策）**：
`TraceMetadataRecorder.recordingContextManager` 包装真实 `ContextManager.maybeCompress`，
只在 `wasCompressed=true` 时经同一 `_safe` 记录 shared-index 的
`compressionDecision`（before/after localEstimate、retained=result.messages.length、
dropped=max(0, history-result)、UTC；不存摘要/原文/usage），无压缩不记、异常透传；
`OptInTraceCapture`/`CliTraceCapture` 暴露 `wrapContextManager`，`chat_bootstrap` 与
`slh_chat` 的 summary manager 在显式 trace 下包装。adapter 2 tests + app 2 tests；
真实两轮 loopback CLI 摘要+trace 探针导出7 records 且回放显示 1 条
compression_decision（498→255，retained2/dropped1），提示 transcript non-usage仍
不入 trace。详见 `docs/tasks/lh205-trace-compression-decisions.md` 与 quality §4.296。

**LH-206 补充（2026-12-21，CLI 显式 SLH_PROFILE 配置解析）**：
`slh_chat.dart` 现仅在显式 `SLH_PROFILE` 时加载 model_profiles/prompt 资产（可选
`SLH_MODEL_PROFILES`，否则 prompt 资产旁的 `model_profiles.json`），按已注册 profile
解析 gateway/model/baseUrlEnv/credentialEnv/预算/thinking/reasoning/allowPrivateHttp/
subagentsEnabled/promptProfile/strategyDefaults；显式 CLI flag 覆盖连接默认，未知
profile/缺失 endpoint/prompt fail-closed 退出64，不静默公网/legacy prompt。无 profile
保持 legacy CLI 行为；summary/tool 策略未显式设置时继承 profile defaults，env 0
可关闭。真实 loopback 验证 profile 的模型/prompt/thinking 请求字段及错误早拒绝；
CLI 不读 UI settings/DPAPI，无 `--no-*` flag。详见
`docs/tasks/lh206-cli-slh-profile.md` 与 quality §4.297。

**LH-207 补充（2026-12-21，CLI profile 开关的显式 env/flag 覆盖）**：
新增 `cliEffectiveSwitch`/`cliEffectiveReasoningEffort`，CLI 在 profile 默认之上按
“显式 flag > 显式 env > profile 默认”解析 `SLH_THINKING`/`SLH_SUBAGENTS`/
`SLH_ALLOW_PRIVATE_HTTP`/`SLH_REASONING_EFFORT`；`max/xhigh→xhigh`、`off/none→none`
与 app 一致。真实 loopback 请求体验证：cloud profile 默认 reasoning summary auto，
`SLH_THINKING=0` 移除 reasoning，`--thinking` 覆盖 env0，`SLH_REASONING_EFFORT=max`
发 effort xhigh。无新依赖/schema；见 `docs/tasks/lh207-cli-profile-switch-overrides.md`
与 quality §4.298。

**LH-208 补充（2026-12-21，真实 gopls 测试调用的合理超时预算）**：
`multi_language_lsp_test.dart` 的 `_tools` 以 `_TestTimeoutTool` 包装：仅对未显式
传 `timeout_ms` 且 schema 支持的调用补 `60000ms`（schema 允许到60s），真实 gopls
冷启动不再受20s测试默认偶尔卡死；显式 timeout 的挂起/拒绝用例保持原值，生产工具
默认20s/上界60s、断言/skip/测试数均不变。真实 Go built-in 15s与 bounded timeout
1s通过；全量门记录见 quality §4.299。详见
`docs/tasks/lh208-real-lsp-test-timeout-budget.md`。

**LH-209 补充（2026-12-21，CLI legacy 预算/系统提示环境变量补齐）**：
CLI 新增 `cliEffectiveIntOption`：`SLH_CONTEXT_WINDOW`/`SLH_MAX_OUTPUT_TOKENS`
按 flag > env > profile > 旧默认，env 非法/越界输出 `预算配置错误` 退64且未创建
gateway；`SLH_SYSTEM_PROMPT` 按 `--system` > env > profile prompt > 默认并作为
code mode 的 systemOverride。真实 loopback 请求体验证 env/flag max_output_tokens
333/222 与 instructions sentinel。另用自定义 prompt 资产 `PROFILE_PROMPT_SENTINEL`
确认 profile prompt 实际加载，并更正 LH-206 仅凭同文长度推断的证据措辞。详见
`docs/tasks/lh209-cli-env-budget-system-prompt.md` 与 quality §4.300。

**LH-210 补充（2026-12-21，Dockerfile/Containerfile 可信 LSP 预设与 basename 路由）**：
新增 built-in `dockerfile`（`docker-langserver --stdio`，`SLH_DOCKERFILE_LANGUAGE_SERVER_PATH`，
`.dockerfile` + 精确 basename Dockerfile/Containerfile）；LanguageServerSpec 新增内置
fileNames/languageIdForPath/supportsPath，registry、diagnostics 文件过滤与 didOpen
languageId 统一使用；custom JSON 当时无 file_names（LH-211 已支持）。临时真实
dockerfile-language-server-nodejs@0.15.0：Dockerfile/Containerfile symbols（FROM/RUN/CMD）、
合法零诊断、FRM 非法2条真实诊断通过；外部分析器仅 temp 安装不入依赖。adapter +2 tests；
详见 `docs/tasks/lh210-dockerfile-lsp-preset.md` 与 quality §4.301。

**LH-211 补充（2026-12-21，可信自定义 SLH_LSP_SERVERS file_names）**：
custom JSON 新增可选 `file_names`（1..32精确 basename，小写去重、无路径分隔符，
仅 [a-z0-9_+.-]），`extensions` 或 `file_names` 至少一非空；language_id 同时映射，
language_ids 的 key 必须列于 extensions 或 file_names 并全覆盖。既有 supportsPath/
languageIdForPath 路径使 custom filename 文件获正确 languageId 和 diagnostics 过滤；
fakewire 真实 code_symbols/diagnostics 及4个反例通过。详见
`docs/tasks/lh211-custom-lsp-file-names.md` 与 quality §4.302。

**LH-212 补充（2026-12-21，CLI legacy SLH_PROVIDER 环境变量）**：
新增 `cliEffectiveProvider`（flag > 非空 SLH_PROVIDER > profile.gateway > openai；
app 同款 openai-responses/openai_responses/anthropic-messages 别名，其他值受控
FormatException）；CLI 在 gateway 前解析非法 env 输出 `provider 配置错误` 退64，
--provider 复用 helper 接受别名。真实 loopback（cloud profile+fake-key+mock SSE）：
SLH_PROVIDER=anthropic 发 `/v1/messages` 得 ANTHROPIC_ANSWER；再 --provider openai
发 `/v1/responses` 得 OPENAI_ANSWER；env gemini 退64且请求数不增。详见
`docs/tasks/lh212-cli-provider-env.md` 与 quality §4.303。

**LH-213 补充（2026-12-21，Prisma 内置 LSP 预设）**：
built-in presets 增 `prisma`（`prisma-language-server --stdio`，`.prisma`→prisma，
`SLH_PRISMA_LANGUAGE_SERVER_PATH`）；temp 真实 `@prisma/language-server@31.13.0`
（Apache-2.0，--ignore-scripts，不入依赖）验证 symbols（Struct db/Function client/
Class User）与合法 schema 零诊断，坏 schema 3条真实 Error validating。初 probe 未传
--stdio 时 server 选择 IPC 立即退出，加 --stdio 后通过。同轮调查
`sql-language-server@1.7.1`（MIT）在 Node v24.21.0 启动
ERR_PACKAGE_PATH_NOT_EXPORTED，无真实 symbols/diagnostics，不接入。详见
`docs/tasks/lh213-prisma-lsp-preset.md` 与 quality §4.304。

**LH-214 补充（2026-12-21，Svelte 内置 LSP 预设）**：
built-in presets 增 `svelte`（`.svelte`→svelte，svelteserver --stdio，
`SLH_SVELTE_LANGUAGE_SERVER_PATH`）；temp 真实 `svelte-language-server@0.19.2`
（MIT，--ignore-scripts，不入依赖）验证 symbols（Variable count/Function increment/
Field button）与源 hash，合法组件2条真实 deprecation 警告，坏组件 js_parse_error/
Expression expected. ERROR，server 标记 Svelte (svelteserver)。不自动安装/构建。
详见 `docs/tasks/lh214-svelte-lsp-preset.md` 与 quality §4.305。

**LH-215 调查（2026-12-21，Vue/GraphQL 候选未接入）**：
temp 真实 @vue/language-server@3.4.4（MIT，typescript6.0.3 peer）用 --stdio 的
symbols/diagnostics/坏组件调用均30s timeout；graphql-language-service-cli@5.0.0
（MIT，server --method stream）能启动但 SDL/query 0 symbols、明显非法 query 也
0 diagnostics。均不满足统一契约，未加入内置、未改代码/测试/依赖；详见
`docs/tasks/lh215-vue-graphql-lsp-investigation.md` 与 quality §4.306。

**LH-216 补充（2026-12-21，CLI 显式 --profile flag）**：
CLI `_Options` 增 `--profile <id>`，`cliEffectiveProfileId` 实现显式 flag >
SLH_PROFILE；flag trim 空报 FormatException（usage+64），未知 id 走原 profile
block 报 `profile 配置错误: Model profile "<id>" is not registered.` 退64。
真实 loopback（mock SSE）三次请求：env local+flag cloud→deepseek model；env
cloud+flag local→qwen model；无 flag env cloud→deepseek（env 回退）；未知/空
flag不增请求。详见 `docs/tasks/lh216-cli-profile-flag.md` 与 quality §4.307。

**LH-217 补充（2026-12-21，Vimscript 内置 LSP 预设）**：
built-in presets 增 `vim`（`.vim`→vim，vim-language-server --stdio，
`SLH_VIM_LANGUAGE_SERVER_PATH`）；temp 真实 vim-language-server@2.3.1（MIT）
验证合法 plugin.vim 零诊断、坏 function 语法 `[vimlsp] unexpected token` 真实
ERROR；documentSymbol 实际0且不伪称符号。`@xml-tools/language-server@1.1.2`
无 bin（仅库），solidity-language-server@0.0.3 未声明 symbols且坏合约零诊断，
均未接入。详见 `docs/tasks/lh217-vim-lsp-preset.md` 与 quality §4.308。

**LH-218 补充（2026-12-21，run_check 显式 JUnit XML 报告摘要）**：
run_check 可选 junit_xml_path（workspace-relative、最后一次 attempt 后读取
≤1MiB UTF-8 报告，reject DOCTYPE/ENTITY）；parseJUnitXmlSummary 按实际
testcase 统计 failure/error=failed、skipped、passed 并输出 junit-xml
test_summary/失败名；success evidence 带 junit_xml_path/test_summary_source=junit_xml，
缺失/畸形写 junit_xml_error 且输出 unavailable，不执行/生成/编造报告。无新
依赖/工具/默认命令。详见 docs/tasks/lh218-run-check-junit-xml.md 与 quality §4.309。

**LH-219 补充（2026-12-21，coverage_summary 只读 JaCoCo XML）**：
coverage_jacoco_xml.dart 无依赖扫描标准 XML/DOCTYPE 声明（不解析 DTD），按
package/sourcefile + line 的 ci/mi/cb/mb 生成 JacocoCoverageSummary 行/分支
计数和未覆盖行；coverage_summary 在 XML 含 <report> 时路由，延续8MiB/UTF-8/
路径/只读/输出12000边界，按最差行覆盖排序；错误/非标准DOCTYPE/实体等受控拒绝。
新增2测试；详见 docs/tasks/lh219-jacoco-xml-coverage.md 与 quality §4.310。

**LH-220 补充（2026-12-21，真实 UIA 测试异步树等待预算）**：
desktop_input_tools_test.dart 的13个真实 UIA 最终状态轮询由100×50ms提升到
`_uiaTreeConvergenceAttempts=200`×50ms（最多10s）；仅测试等待常量/替换，生产
逻辑、批准、窗口重验、动作、严格断言不变；LH-214/219 已记录的两个偶发用例
定向通过。详见 docs/tasks/lh220-uia-real-test-wait-budget.md 与 quality §4.311。

**LH-221 补充（2026-12-21，coverage_summary XML 按真实根元素路由）**：
`_coverageXmlRootName` 跳过 BOM/空白/XML prolog/注释/DOCTYPE（引号/内部子集）
后读第一个根元素；coverage_summary 只有根为 report 才走 JaCoCo，否则走原有
Cobertura，避免注释中 `<report` 误导。+1 路由回归（Cobertura 含假 report 注释 +
JaCoCo 含 BOM/标准 DOCTYPE/假 coverage 注释）通过。详见
docs/tasks/lh221-coverage-xml-root-routing.md 与 quality §4.312。

**LH-222 补充（2026-12-21，coverage_summary 只读 Clover XML）**：
新 coverage_clover_xml.dart 解析 Clover coverage→project→file：按 type=stmt
line num/count 计语句行与 uncovered_lines；分支取 file-level metrics 的
conditionals/coveredconditionals；method/cond 行不计语句。coverage_summary
在根 coverage 的 Cobertura 解析失败后尝试 Clover，成功输出 clover XML summary；
沿用8MiB/只读/路径/输出边界，tool schema 同步。新增2测试；详见
docs/tasks/lh222-clover-xml-coverage.md 与 quality §4.313。

**LH-223 补充（2026-12-21，run_check JUnit XML 路径边界回归）**：
test-only 真实 bash run_check：junit_xml_path 的越界 `../outside.xml`、1MiB+1
超大、畸形 XML 均 unavailable 且 evidence junit_xml_error/无 test_summary_source，
外部 secret 内容不进输出/不伪造；UTF-8 BOM 有效报告正常 junit-xml 摘要。无生产
改动；详见 docs/tasks/lh223-run-check-junit-boundaries.md 与 quality §4.314。

**LH-224 补充（2026-12-21，coverage XML BOM/max_files 边界回归）**：
test-only：JaCoCo/Clover 加入现有 UTF-8 BOM 全格式 cases；两格式各3文件
max_files=2 时 files3/showing 2 of3/Truncated/Summary2 shown of3、不含被截掉
Best、输出≤12000、报告 bytes unchanged。无生产改动；详见
docs/tasks/lh224-coverage-xml-bom-bounds.md 与 quality §4.315。

**LH-225 补充（2026-12-21，真实 JaCoCo 0.8.13 报告验证）**：
用 Zulu Java25 + 官方 JaCoCo 0.8.13 runtime agent/CLI nodeps（仅系统 temp，
未入库依赖）对一个迷你 Java Calculator 分支程序生成真实 exec/XML/HTML；
coverage_summary 真实读数 lines7/9(77.8%)、branch3/4(75.0%)、uncovered_lines=3,11
与 JaCoCo LINE/BRANCH counter 一致。真实 XML 仅 sessioninfo id/time 脱敏后固化为
packages/slh_adapters/test/fixtures/jacoco_0_8_13_calculator.xml 并新增回归
（adapters299→300、总485→486）；临时 jar/class/报告已清理。详见
docs/tasks/lh225-real-jacoco-report-validation.md 与 quality §4.316。

**LH-226 补充（2026-12-21，slh_chat --list-profiles 只读目录）**：
CLI 在 help 后/选择/预算/gateway 前处理 --list-profiles：既有 resolver 读
prompt/model profile 资产，renderCliModelProfileList 按 id 输出 id/displayName/
gateway/model/prompt/images（单行/限长，不含 endpoint/credential 环境变量名/
密钥）；无模型请求/API key；坏资产 profile 配置错误 退64。+2 app tests
（renderer 排序/扁平化/裁剪/省略环境字段；真实 bundled dart subprocess 无 key/
unreachable URL 退出0、缺资产64）；app59→61、总486→488。详见
docs/tasks/lh226-cli-list-profiles.md 与 quality §4.317。

**LH-227 补充（2026-12-21，slh_trace --summary-only 只读摘要）**：
renderTraceMetadataReplay 可选 summaryOnly=false；true 同样校验≤2000/递增/
全部记录，输出原 records/counts/tokens/compression 摘要并以 timeline_omitted
替代时间线，无 timeline 记录。slh_trace CLI 支持 --summary-only 位于路径前/后，
仍恰好一非 flag 路径；缺路径/未知 flag64、坏 trace65、缺失66，无写/无网络/
无模型；-h/help 更新。+2 tests（domain88/app62，总490）。详见
docs/tasks/lh227-trace-summary-only.md 与 quality §4.318。

**LH-228 补充（2026-12-21，slh_chat/slh_trace --version）**：
新 cli_version.dart 共享 slhCliVersion=0.1.0+1，自动化测试校验与 pubspec version
一致；slh_chat/slh_trace 新增 --version，在资产/密钥/网络前输出
`slh_chat/slh_trace <version>` 并退出0，usage 同步。新 cli_version_test.dart
3 tests（pubspec同步；trace --version无需路径；chat真实子进程缺失资产/未知
profile/localhost:1/fake key仍退出0）；app62→65、总490→493；format182→184、
arch94→95（新 lib+test 文件）。详见 docs/tasks/lh228-cli-version.md 与
quality §4.319。

**LH-229 补充（2026-12-21，slh_trace --json 聚合摘要）**：
domain TraceReplaySummary.toJson/新 renderTraceMetadataSummaryJson，固定 schema
slh.trace.metadata_summary.v1、scope loaded_records；仅 record_count/counts/
tokens(provider_reported/local_estimate separately)/compression 聚合，无
timeline/原始记录/标识字段；CLI --json（可路径前/后，与summary-only同用JSON
优先），完整读取校验/退出码不变。+2 tests（domain89/app66，总495）；format184/
arch95不变。详见 docs/tasks/lh229-trace-json-summary.md 与 quality §4.320。

**LH-230 补充（2026-12-21，TOML 内置 preset / 真实 taplo 0.10.0）**：
language_server_registry.dart 增 built-in toml preset：.toml→toml，command
taplo，args ['lsp','--no-auto-config','stdio']，env
SLH_TOML_LANGUAGE_SERVER_PATH，安装提示官方 release。临时官方 Windows x86_64
zip（仅系统 temp，已删除）经真实 built-in preset test 24s过：7 symbols（Object
project/String name/Boolean enabled，hash不变）、合法 0 诊断、坏 TOML
`ERROR pyproject.toml:1:9 [Even Better TOML] expected "]"`。新增1条件真实 test
（adapters300→301、总495→496）；format184/arch95不变。详见
docs/tasks/lh230-toml-taplo-preset.md 与 quality §4.321。

**LH-231 补充（2026-12-21，slh_chat --list-profiles --json）**：
cli_profile_assets.dart 新 renderCliModelProfileListJson：固定 schema
slh.cli.model_profiles.v1、profiles 按 id 排，字段 id/display_name/gateway/model/
prompt_profile/images(bool)，沿用单行化/限长/公开字段省略；单行 JSON+\n。CLI
usage 加 --json，仅可与 --list-profiles 合用（否则 --json 单独报错64）；坏资产仍
profile配置错误64；无模型/密钥/网络/新依赖。扩展 renderer 断言+新真实 CLI 子进程
test；app66→67、总496→497；format184/arch95不变。详见
docs/tasks/lh231-list-profiles-json.md 与 quality §4.322。

**LH-233 补充（2026-12-21，Bash/Shell preset 的 shellcheck 诊断验证）**：
仓库已有 built-in bash/displayName Bash/Shell preset，本轮不新增第二条。临时真实
bash-language-server 5.8.1 + shellcheck 0.12.0 探针：缺 shellcheck 时坏脚本被
误报0诊断；补 shellcheck 后坏脚本真实4诊断（SC1073/SC1010/SC1050/SC1072）、
合法0诊断且 symbols可用。registry 现有 Bash installHint 追加 shellcheck
依赖/安装 URL；原 Bash 合规 test 条件加 shellcheck、追加坏脚本诊断断言。
无依赖/权限/存储；计数仍497/adapters301/format184/arch95。详见
docs/tasks/lh233-bash-preset-shellcheck-diagnostics.md 与 quality §4.324。

**LH-234 补充（2026-12-21，Bash 诊断缺 shellcheck fail-closed）**：
LanguageServerSpec 新增可选 diagnosticsUnavailableReason；_BuiltinPreset 新增
diagnosticHelperCommand/InstallHint，现有 Bash 标记 shellcheck。
_buildBuiltinServers 在可信 env 用 _findExecutableOnPath 检查：缺 shellcheck 给
`Bash/Shell diagnostics require shellcheck on PATH. Install ...`，存在则 null。
_codeDiagnosticsLsp 在读取/spawn 前 reason 非空即 fail（isError=true），不再
false-clean；custom 或其他 preset 无新 guard。新增纯 registry+工具测试
（adapters301→302、总497→498）；format184/arch95不变。加 guard 后尝试重新
临时下载真实 bashls/shellcheck 时 GitHub 网络 TLS重置未能复跑，已清理临时目录；
LH-233 的 pre-guard 真实运行仍留证。详见 docs/tasks/lh234-bash-diagnostics-missing-shellcheck.md
与 quality §4.325。

**LH-241 补充（2026-12-21，slh_chat --model-profiles 显式资产路径）**：
_Options 新 modelProfilesPath；parse `--model-profiles <path>` trim/空值报错，
usage 更新；listProfiles 分支与 profile 选择分支都改 explicitPath:
options.modelProfilesPath ?? _env('SLH_MODEL_PROFILES')，flag > env > prompt
资产旁默认；--prompt-assets 不变。新增真实子进程 test：显式有效路径覆盖缺失env
退出0/profiles2，显式缺失路径覆盖有效env退出64/stdout空/stderr含资产不存在
且无fake key。app67→68、总498→499；format184/arch95不变。详见
docs/tasks/lh241-cli-model-profiles-flag.md 与 quality §4.331。

**LH-243 补充（2026-12-21，真实 pytest 9.1.1 JUnit XML fixture）**：
本机pytest9.1.1生成临时--junitxml（pass/fail/skip三用例，exit1/1 failed,1 passed,
1 skipped）；真实XML853 bytes带nested testsuite/failure `&#10;`/`&gt;`等。
固化为脱敏 fixture pytest_9_1_1_junit_sample.xml（807 bytes，仅time/timestamp/
hostname/temp路径清理）；test_failure_parser_test 新 real-pytest test 经run_check
输出junit-xml failed1/passed1/skipped1/failed_tests test_sample::test_fails，evidence
source/path/framework、bytes不变。adapters302→303、总499→500；format184/arch95
不变。详见 docs/tasks/lh243-real-pytest-junit-validation.md 与 quality §4.333。

**LH-246 补充（2026-12-21，--model-profiles 真实 loopback profile 请求 E2E）**：
新 app test：HttpServer loopback Responses SSE mock + 复制真实 model_profiles
到temp仅改local profile.model为sentinel explicit-profile-model；真实bundled
dart子进程用 --profile/--model-profiles(temp)/--prompt-assets 发起请求（env
SLH_MODEL_PROFILES缺失、SLH_STRATA_BASE_URL localhost、fake key仅在env）；断言
exit0、stdout含mock文本、stdout/stderr无fake key、mock请求JSON.model==sentinel。
app68→69、总500→501；format184/arch95不变。详见
docs/tasks/lh246-model-profiles-loopback-e2e.md 与 quality §4.336。

**LH-248 补充（2026-12-21，working_set red_list）**：
用户授权 ABC 自主决定后，恢复目标先做 A（C5结构化长期记忆）：现有
working_set goal/decisions/next_steps/files/constraints 之外新增 red_list
（已知死路/危险做法），同样 max20×1000/状态16000字节上限、get/set/clear、
旧状态缺字段默认[]、动态上下文 untrusted/maxChars/UTF-16安全；无新依赖/
权限/存储/prompt。扩展原 persistence/dynamic context tests；计数仍501。
详见 docs/tasks/lh248-working-set-red-list.md 与 quality §4.338。

**LH-249/250 补充（2026-12-21，只读 trace 展示首切片）**：
LH-249 先定义只读安全边界（app 显式读一个 bounded trace，UI 只接收已校验
summary/已清洗文本，不 IO/不自动扫描/上传；rotation/加密/恢复另需 ADR）。
LH-250 实现 `slh_ui.TraceMetadataSummaryPanel`（新lib+widget test），主题 token
展示八项 metadata counts、provider/local tokens分列、compression recorded值、
readonly/untrusted/partial说明；可选 timeline作为有界纯文本Text不解析 Markdown/
HTML；无IO/路径/回调/新依赖；尚无app可见入口/文件选择（下一片）。全量通过：
503测试（domain89/contracts2/adapters303/UI40/app69）、format186/arch96、
Windows Release40.2s。详见 docs/tasks/lh249-trace-readonly-ui-design.md、
lh250-trace-metadata-panel.md 与 quality §4.339/§4.340。

**LH-251 补充（2026-12-21，只读 Trace 查看器 app 接线）**：
UI 新 traceMetadataLoaderProvider（默认 null，无 IO）、SlhTraceViewerButton /
SlhTraceViewerDialog；settings dialog 仅在 loader 注入时显示按钮；手动路径→只读
加载→TraceMetadataSummaryPanel+纯文本 timeline；空路径/loader异常安全报错不
回显raw；无自动扫描/上传/写盘/执行/恢复。app 新 trace_viewer_loader.dart 用
readTraceMetadataFile→summarize/render，main 两个 ProviderScope 注入真实loader。
新 UI widget tests+3、app test+1；总503→507（UI43/app70）、format191/arch99、
Windows Release32.6s。限制：仅 widget tests未做真实桌面交互截图/无OS文件选择器/
无rotation/加密/恢复。详见 docs/tasks/lh251-trace-viewer-app-entry.md 与 quality §4.341。

**LH-253 补充（2026-12-21，C6 只读能力清单目录审计）**：
用户授权ABC后完成A首切片、B只读trace查看器，开始C安全只读切片：同
`capabilityManifestRead`门控新增只读`capability_manifest_catalog(paths:[1..8])`，
显式workspace路径 canonical containment/每份≤64KiB strict UTF8/LH-186 decoder/
重复拒绝/整调用fail-closed，按路径排序输出摘要与sha256（无raw prompt/evidence/
limitation），明确NOT installed/enabled/executed。单文件audit行为不变（共用内部
formatter）；无安装/启用/执行/自动扫描/存储/新依赖；ADR0012仍Proposed仅追加注记。
新增1 adapters test，adapters303→304、总508→509；format191/arch99不变，Release
31.8s。详见 docs/tasks/lh253-capability-manifest-catalog.md 与 quality §4.343。

**LH-257 补充（2026-12-22，ADR0014 首切片：会话内 staged capability）**：
用户接受 ADR0014 后实现：同 capabilityManifestRead 门控新增
capability_manifest_stage(path)/capability_manifest_staged({})；_Workspace 会话内存
仅暂存已校验声明（max8、dup id拒绝、新实例清空），默认 enabled=false/
injected=false/persist=false；列出id@vN/kind/file/sha256，无raw，无写盘/注入/
执行/联网。新增1 adapters test，适配器304→305、总509→510；format191/arch99
不变，Release44.6s。真实安装/启用/执行/隔离仍未实现。详见
docs/tasks/lh257-session-staged-capabilities.md 与 quality §4.347。

**LH-258 补充（2026-12-22，ADR0014 第二切片：持久化 manifest 声明安装存储）**：
新公共 `CapabilityManifestInstallStore(Directory root)`（slh_adapters导出）：
installFromWorkspace 校验 explicit workspace相对路径/canonical containment/
≤64KiB strictUTF8+decoder 后复制原字节到explicit root；`sha256(id).json`命名，
最多32份、重复id/目标存在拒绝、唯一temp flush+rename失败清理不覆盖；
listInstalled仅读匹配文件名元数据/校验id哈希/decoder，损坏或篡改fail-closed。
仅受信组合根库primitive，尚未接app/UI/CLI/模型工具；无enable/execute/inject/
network/新依赖；全部条目默认禁用声明副本，无卸载接口。新2 adapters tests，
adapters305→307、总510→512；format193/arch100，Release32.3s。详见
docs/tasks/lh258-persistent-manifest-install-store.md 与 quality §4.348。

**LH-261 补充（2026-12-22，声明安装 store 的受控 CLI 入口）**：
新 bin `slh_capabilities.dart` + app `capability_manifest_cli.dart`：显式
`--store <dir>` 执行 list/install/upgrade/uninstall；复用声明安装 store；
输出仅元数据且 enabled=false executed=false，退出码0/64/65/66，--help/--version；
无默认store路径/联网/密钥读取/模型工具/执行/注入；仍为禁用声明副本。新app tests
+2（app70→72、总512→514）；format193→196、arch100→101，Release5.7s。限制：
仅声明管理CLI，无UI/交互审批/真实启用/隔离；无真实TTY走查。详见
docs/tasks/lh261-capability-manifest-cli.md 与 quality §4.351。

**LH-264 补充（2026-12-22，只读能力声明 UI）**：
UI新 CapabilityDeclarationSummary/Loader provider（默认null）与
SlhCapabilityDeclarationsDialog/Button；settings dialog仅loader注入时显示入口；
显式store目录→只读列出id/version/kind/sha256/stored_name/enabled=false/
executed=false；空路径/loader错误安全，无IO/安装/升级/卸载/启用/执行。
app新 capability_declaration_loader 调 store.listInstalled→UI摘要，main两分支
注入；新UI tests+3、app test+1，总514→518（UI47/app73）、format201/arch104、
Release48.6s。限制：只读列表，无真实桌面截图/TTY走查。详见
docs/tasks/lh264-capability-declaration-viewer-ui.md 与 quality §4.354。

**LH-266–273 补充（2026-12-22，C6 声明读取→审批租约链）**：
LH-266 纯domain `CapabilityActivationGate`/不可伪造 `CapabilityActivationLease`：
复用既有 `SlhInputApprovalBroker` 的单次request/decision，无surface/denied/
cancel/disposed fail-closed；LH-270 补 explicit session/task scope（默认session，
仅manifest allowedScopes，审批动作按scope显示，同id异scope需先revoke）；LH-271
补重叠审批不创建并发租约与revokeAll回归。LH-272 `CapabilityManifestInstallStore.
readInstalledManifest(id)`：重新校验store记录/≤64KiB strict decode/id与记录名，
缺失null/tamper抛FormatException；LH-273 `InstalledCapabilityActivationService`
只把经readInstalledManifest校验的声明交gate，缺失/未允许scope不调审批；新增
2 adapters tests（adapters307→309、总526→528、format205、arch106）。**仍仅
声明/审批状态/可信读取库primitive：无真实host wiring、prompt/tool注入、权限授予、
插件代码执行或隔离沙箱。** 详见 docs/tasks/lh266-capability-activation-lease.md、
lh270-capability-activation-task-scope.md、lh272-read-installed-manifest.md、
lh273-installed-activation-service.md 与 quality §4.356、§4.360、§4.362、§4.363。

**LH-277–283 补充（2026-12-22，用户确认仅声明型模板后的 CLI 接线）**：
用户回复“按你的建议做”，确认最小边界：仅声明型 prompt/tool 模板贡献，不允许
插件代码/子进程/FFI/原生DLL/网络/后台常驻；逐次审批、预算、默认关闭、不自动执行；
未新增签名/来源认证门槛（本地未验证标记），持久化/隐私沿用现有显式store。
LH-277 `InstalledCapabilityPromptPlan`/planPromptContributionForLease：store重验
manifest、gate active lease、id/version/scope/预算匹配，否则null；LH-278有界
`renderCapabilityPromptContribution`（≤12000，fail-closed不输出半段/明确untrusted标记）；
LH-279 `CapabilityPromptContext.render` 按id排序逐项重验合并；LH-280 app
`activateCliCapabilityPromptContext` 复用终端promptCliInputApproval逐id y/yes审批；
LH-281 `slh_chat --capability-store`+重复`--capability-id`（同用1..8）在gateway/网络
前批准后将workingSet+capability动态区交HarnessPromptAssembler（stable prefix不变；
默认无flags旧行为）；LH-282真实assembler动态区/前缀回归；LH-283真实
OpenAiResponsesGateway→本机loopback HttpServer捕获instructions含capability动态区/
STABLE前缀并收到mock文本（测试内fake读入，无外网）。最新全量**533测试**
（domain95/contracts2/adapters310/UI48/app78）、format207、arch107、Windows Release。
**限制：无真实交互终端子进程完整E2E/桌面走查、无tool模板schema/工具注入/插件
代码执行/沙箱；仅声明型prompt片段动态上下文。** 详见 lh277–lh283 任务卡与
quality §4.367–4.373。

### C6. 可选能力宿主与插件

MCP、ACP、后台任务、长期 memory、轨迹/插件市场等仍是**已登记的候选**，不是承诺。
每项另立任务卡 + ADR + manifest（id/version/权限/scope/预算/质量证据/卸载），先做
最小真实只读场景，默认关闭、关闭零影响、可卸载、可审计。任何 capability 不得直接往
稳定前缀堆文本；提示贡献必须是可枚举、有版本、有预算的片段。当前 P2 的
manifest/switch/budget 纯 domain 骨架可供接缝；已有声明副本安装store与声明型
prompt片段动态上下文接线，但尚无真实可执行插件宿主/沙箱。

## 4. 横向工作流（每阶段只做最小必要）

### 4.1 Prompt / 模型评测

- 单一资产来源 + 版本化 pack（base/code/tools/workspace/compaction/model style）；
- R1 token 账本、R3 prefix hash、工具面同步、override/未知变量 fail-fast；
- 两个目标模型分别报告：DeepSeek V4.1 Flash 与本地 Qwen4-35B-A3B（Strata）；
  同一任务、同工具 schema、同验证器；不要用不同窗口/策略的旧 gate 为新配置背书；
- 先做 C1 只读最小 prompt 基线，C2 再加编辑/验证；每个新段回答 R1；
- 关注“永远小而准”，不把参考仓的高功能面复制成常驻提示模板。

### 4.2 安全与权限

- 最小权限、默认 ask/read-only、deny 优先、路径 canonicalization/symlink 边界；
- 固定沙箱/审批/密钥规范；模型可见事实不能替代运行时强制；
- 外部内容（web/AX/文件/工具输出）不可信，数据与指令分离；来源/附件/通知标签清晰；
- 敏感数据最小化：不打印/不存 secret；DPAPI 是 Windows 当前实现，其他平台诚实不可用；
- 高风险动作（写、删除、push、发送消息、支付、上传、全局键鼠）分级确认。

### 4.3 质量与证据

- 测试金字塔、同任务 A/B、硬约束零回退、总体 ≤3% 用户门槛；真实测试用 provider usage，
  不让本地估算冒充；一次运行/无 seed 的统计限制要写明；
- 每阶段更新 `docs/quality.md`：命令、平台、结果、已知限制；
- 不跳过失败检查、不写假绿色、不伪造运行记录/截图/日志。

### 4.4 跨平台

- 六个目标：Windows 10/11、macOS 27+（Apple Silicon）、Ubuntu 26.04+、Android、iOS；
  HarmonyOS 后续单独确认；Web 不支持；
- **PC 三平台统一 bash（Windows 必须 MSYS2/Git Bash）**；缺失时 fail-closed 并给修复；
- 生成/构建/实测分别记录；Windows 的构建不代表 macOS/Ubuntu/移动端已通过；
- 平台能力矩阵透明：例如 LSP、CUA、安全存储、shell 在哪些平台真实可用。

### 4.5 UI / 可观测性 / 设置

- 保持 Iris/Midnight Iris、三栏/窄屏、真实数据、低噪声 DSH 式时间线、消息时间戳；
- 设置界面快速选择 profile、持久保存全部配置、密钥 write-only、明确来源/错误；
- 任何 capability/测试/automation 状态必须来自真实对象；无数据就空态，不做假任务；
- 事件日志/预算/工具调用状态可读，未知显示 unknown；大输出指向本地 artifact；
- 用户界面不直接读 key/不创建网络客户端；边界在 app composition root。

### 4.6 文档、参考与知识资产

- 参考快照必须记 commit/日期/许可证/路径；调研报告和实现一致才可引用；
- prompt/架构/路线改动同次更新 design-principles、roadmap、target-architecture、
  README/AGENTS；若改变强约束先改宪法/ADR 并获用户确认；
- 每次重要实验落盘报告，不覆盖旧证据；未验证平台/能力写清楚。

## 5. 阶段门与完成定义

进入下一阶段前必须同时满足：

1. **范围**：只做当前阶段确认的范围；范围外保持诚实未实现，不偷偷开下一阶段。
2. **契约**：接口/schema/错误/权限/预算/取消/失败语义有定义与测试。
3. **验证**：直接相关测试 + 全量检查（format/analyze/architecture/tests/必要构建）；
   真实任务证据；未验证平台/能力单列。
4. **安全**：不引入 secret/越界/绕权路径；高风险动作的审批/回滚/拒绝有验证。
5. **成本**：新增 prompt/tool schema/依赖有 R1/R2 说明；默认关闭未证明的能力。
6. **文档**：路线/架构/配置/UI/质量/README 同步；ADR 记录不可逆选择。
7. **确认**：汇报事实/限制/下一步；等用户明确确认后才开始下一阶段。自动 commit 可依
   用户夜间授权；**push 和 tag 仍需用户逐次明确指令**。

## 6. 现在（2026-12-20）明确不做什么

- 不实现 C1 及以后任何代码工具/工作区指令 loader/审批/shell/test runner，除非用户确认；
- 不把调查报告中参考仓的功能当成本项目已实现；不引入 MCP/ACP/子代理/长期记忆/
  后台/代码执行插件或新依赖；
- 不新增 provider，不训练/微调模型，不宣称 OSWorld/其他参考基准分数是 SLH 结果；
- 不自动 push、不打新 tag、不移动旧 tag；本地提交可以按已获授权进行；
- 不重新打开已由用户确认的质量门槛来“顺手优化”。

## 7. 等待用户确认的下一步

1. **确认 C0 规划并批准进入 C1（只读 code copilot）**；或先调整阶段顺序/范围。
2. C1 的语料优先级/仓库类型/是否含多语言/是否允许读取用户真实仓库；
3. Windows bash 前置政策细节：Git for Windows 与 MSYS2 哪个为首选、安装/检测检测点
   （启动 preflight vs 首次 code 工具）、错误提示内容；
4. C4 受控输入：用户已确认 **C（A、B 都做，全部授权）**；[ADR 0010 已接受并交付首切片](decisions/0010-c4-controlled-input-proposal.md)；LH-95 交付逐调用审批 seam + browser_interact（A），LH-96 交付 desktop_interact（B）；更广 CUA/应用授权仍需另立小步
   与 LH-82 决策卡；请选择首个切片 A 浏览器隔离 headless / B Windows UIA /
   C 两者 / D 暂缓，并确认 UI+CLI 逐调用审批与初始动作/限额；未确认前不实施；
5. 设置/安全后续：macOS/Linux/移动端密钥库适配、会话历史是否持久化的时间点；
6. 模型提示实验预算、云端真实调用额度（之前 150k authorization 是否仍适用）与
   质量语料来源；
7. 未来的 MCP/ACP/后台/memory/多 agent 候选各自何时启动、所需 ADR 与依赖。

## 8. 历史沿革（简表，不删除已实现事实）

| 日期/阶段 | 事实 | 详细证据 |
| --- | --- | --- |
| 第 1 步 | Flutter 工程/六目标壳/分层/双主题壳/原则文档 | 旧路线历史、quality、README |
| 第 2 步 | 三契约接口、领域模型、token/budget/cancel/event | domain/contracts tests |
| 第 3 步 | `agentic_harness 2.2.0` 适配，vendor 不越过 harness 目录 | adapters tests/ADR 0001/0002 |
| 第 4 步 | OpenAI Responses/Anthropic Messages、CLI、真实流式 UI、DSH 时间线 | provider/ui/quality 记录 |
| 第 5 步 | 摘要/截断/预算仪表盘、用户质量门槛确认 | 30/30 四 arm gate_met、§4.4–4.13 |
| P2 安全窄版本 | `SLH_PROFILE` profiles、`cloud_strong.v1` prompt asset、capability manifest/switch/ledger | quality §4.14–4.15，commit `903c6f5` |
| P4 最小版 | 本地设置 JSON、Windows DPAPI、设置/快速选择、消息时间戳 | ADR 0006、quality §4.16、commit `79d1081`/`d55594b` |
| 调研 | 四家开源 Harness prompt/code 系统报告 | 本表首链接、commit `e2008ef` |
| C1 | 只读 code copilot 最小闭环：工具层/指令/prompt/多步循环/设置 | 本地 C1 commit、quality §4.17 |

> 旧“五步”细节仍保留在 git 历史和 `docs/quality.md` 历史证据中；今后路线以本页
> Stage C 为准。旧的 P1–P9 目标架构表已合并为本文 Stage C/C5/C6，避免两套路线漂移。
