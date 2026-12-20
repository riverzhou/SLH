# ADR 0009：任意语言的可信项目检查注册表

> 状态：**已接受（2026-12-21）**。依据：用户在本轮再次明确要求以“完善、完备、
> 强大的编程助手”为阶段目标，覆盖所有编程语言并自主排期持续执行；沿用已有的
> 编程助手长程授权。本 ADR 只决定**用户进程环境**如何增加项目检查命令；不扩大
> 文件、网络、发布或键鼠权限，不改变既有 `project_checks`/`run_check` 执行权限。

## 背景

`project_checks` 已能从真实 manifest 发现 Dart/Go/Rust/Python/TypeScript/Node/
.NET/Maven/Gradle/CTest 项目检查，但其余语言（例如 Ruby、PHP、Swift、Elixir）
即使本机有标准 runner，也没有可发现的 check id，模型只能绕过证据闭环直接用
bash。这不是“所有语言”的产品目标所允许的长期终态。

同时，不能把工作区文件（README、manifest、AGENTS 等）中的命令行自动当检查执行：
那会把“读取一个仓库”升级成执行仓库选择的命令。语言服务器已经用可信进程环境
`SLH_LSP_SERVERS` 解决了同类问题（ADR 0008）；项目检查需要同样的边界。

## 决定

1. 新增**只读、解析时校验**的环境 JSON `SLH_PROJECT_CHECKS`（最大 64 KiB），
   根对象只能含非空 `checks` 数组（最多 64 项）。每项只能含：
   - 必填小写 `id`（1–64 字符，字母开头，字母/数字/`_`/`-`）；
   - 必填小写 `kind`（1–32 字符，同一字符集；`test` 保留测试语义）；
   - 必填单行 `command`（trim 后非空、≤4096 字符、无控制字符）；
   - 可选 `manifest`（≤240 字符，相对路径，拒绝空段、`.`、`..`、绝对路径、
     盘符路径；`\` 归一化为 `/`）。
2. 配置只来自用户**进程环境**或 `createCodingWorkspaceTools(... environment:)`
   嵌入覆盖；不读工作区文件，不接受模型输入，不写盘/日志/prompt。未知字段、
   重复 id、坏类型、越界内容 fail-closed：`project_checks` 与 `run_check` 都
   返回带 `SLH_PROJECT_CHECKS` 的明确错误，不退回只列内置检查。
3. `manifest` 相对于本次发现目录（默认 workspace 根；`workdir` 时相对该目录）。
   文件不存在则该项不出现；文件存在但不是普通文件，或符号链接解析后逃出该目录，
   则明确错误。省略 `manifest` 表示用户配置后总在该发现目录出现。
4. `command` 由既有 `run_check` 的真实 bash 路径原样执行，保留既有
   timeout/后台 handoff/attempts≤2/输出上限/证据日志。因为命令来自用户可信配置，
   允许 shell 语法；不读取 README/AGENTS 的命令片段，不为自定义项新增环境变量或
   安装/下载逻辑。
5. 自定义 id 与当前发现到的内置 id 冲突时 fail-closed，返回明确错误；不静默覆盖。
   自定义项永不接受 `test_filter`（没有通用安全的 runner 参数协议），也不套用内置
   test parser；证据 `source` 记录 `SLH_PROJECT_CHECKS` 及可选 manifest。
6. 仅在既有 edit 工具面可用，沿用已有权限。无新依赖、新 provider/模型、新存储或
   新命令执行工具；默认未设置环境变量时零自定义检查、零执行。

## 备选与拒绝

- **继续逐个硬编码语言发现**：拒绝为主方案。每门语言不适配任意语言；保留内置
  manifest 发现作低摩擦默认，自定义注册表补空缺。
- **从 `.slh/checks.json`、README、AGENTS 或模型参数读取命令**：拒绝。仓库内容
  可被外部贡献者/模型写入，读取即执行会突破权限边界；将来若做 UI/工作区配置需
  独立存储、显式用户确认与威胁模型。
- **把命令写成 argv 数组、完全无 shell**：留待未来更强结构化协议；当前标准测试
  命令普遍依赖引号/管道/环境变量，而且现有 bash 已是用户明确开启的执行能力。
  注册表仍然只来自可信进程环境，且所有单行/长度/控制字符限制在解析时强制。
- **自动识别任意 manifest 并猜命令**：拒绝。会制造虚假绿色/错误命令；用户显式
  配置的 command 才是可核对来源。

## 后果

- 正面：任意语言的用户可把本机已有 runner 接入同一 `project_checks` →
  `run_check` → 退出码/日志/证据闭环，无需修改 SLH 核心或新增依赖；工作区不能
  自选命令。
- 成本：`project_checks` 工具 description 增加约一行英文提示（常量 token，见
  quality §4.102）；新增一个纯配置解析文件与测试。没有新增 schema 字段、prompt
  资产或运行时常驻后台。
- 限制：真实工具链只在本机可用范围内验证；新增语言 plumbing 以合成 manifest/
  真实 bash 命令测试，未执行 Ruby/PHP/Swift 等真实 runner；自定义项无结构化
  测试摘要/过滤；配置不持久化、无 UI/CLI 写入助手；每个进程环境需要用户显式设置。

## 重审

若需要 UI 配置、工作区级配置、结构化 argv/过滤参数、自动发现更多真实 manifest、
或把自定义检查带到其他入口（除 `createCodingWorkspaceTools`/CLI code-mode），
应先扩展本 ADR 并补充权限/验证证据。

## 补记（LH-78，2026-12-21）

在同一可信注册表/权限边界内，为自定义 `kind:"test"` 检查增加可选
`test_filter_template`（单行 ≤4096 字符、无控制字符、恰好一个 `{filter}` 占位符）：

- 配置仍只来自用户进程环境/嵌入覆盖；非 `test` kind、错误类型、缺失/重复占位符
  均 fail-closed。未提供模板的自定义项保持原行为：带 `test_filter` 明确 error；
  filter 不提供时不使用模板，仍执行原 `command`。
- `run_check.test_filter` 沿用既有 trim 非空≤300/无控制字符校验；模板中唯一的
  `{filter}` 用现有 `_bashSingleQuote` 替换为单个带引号参数（单引号转义），
  不添加新 shell 求值或命令来源。`executed_command` 记录展开后命令，
  `test_filter` 记录原值；其他 timeout/后台/attempts/日志/evidence 不变。
- 无新增结构化摘要/coverage/备用 runner；模板仍允许可信 shell 语法。没有运行
  真实 Ruby/PHP/Swift/Elixir 工具链；只用真实 bash printf 参数与注入探针验证。
