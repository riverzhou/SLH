# LH-28 编程助手长程任务卡：工作区符号搜索自动语言选择

> 状态：**已完成（2026-12-20）**。承接 LH-22–LH-27；用户授权长程目标自动排期
> 执行。本卡只解决 `code_workspace_symbols` 省略 `path` 时在非 Dart 仓库里
> 误用 Dart 默认的问题；不扩大到新的诊断/写入功能。

## 1. 目标

1. **固定优先级 manifest 推断**：当 `code_workspace_symbols` 未给 `path` 时，按
   `pubspec.yaml→Dart`、`go.mod→Go`、`Cargo.toml→Rust`、`pyproject.toml`/
   `requirements.txt`/`setup.py`/`pyrightconfig.json→Python`、`tsconfig.json→
   TypeScript`、`compile_commands.json`/`CMakeLists.txt→C/C++` 的固定顺序检测
   工作区根目录 manifest；全部不存在时回退 Dart（保持旧行为）。已识别 manifest
   但对应 server 不可用时如实报缺 server，不静默回退 Dart。
2. **自动 seed**：非 Dart server 自动选一个同扩展 workspace 源文件作 didOpen
   seed（`_walk` 有界结果中优先根目录/较浅路径，再字典序），读 text/sha256；
   没有匹配源文件给明确 error 并提示给 path/添加源文件；不跳过认证/忽略目录。
3. **可解释输出**：stdout 增加 `selection: explicit path` / `selection: auto:
   <manifest>` / `selection: default Dart (no recognized manifest)`；保留显式
   path 旧行为、seed sha256、symbol 结果限制；描述与 path schema 说明自动规则。
4. **真实证据**：Dart pubspec 默认（旧测试）、Go `go.mod`、C `CMakeLists.txt`、
   Python pyproject（pyright）、TypeScript tsconfig、Rust Cargo.toml 的真实
   `code_workspace_symbols` 无 path 都选对 server 并返回真实符号；缺失 server
   时不回退 Dart。无新依赖/工具/prompt 资产（只改一个 description/schema）。

## 2. 里程碑

| ID | 交付 | 验收 | 状态 |
| --- | --- | --- | --- |
| LH-28.1 | manifest 推断 + seed 选择 | 固定优先级/回退 Dart/缺 server fail-closed/浅层 seed 排序；显式 path 仍优先 | **已完成** |
| LH-28.2 | handler/output/description | selection 行；seed 与旧输出兼容；≤12000；description/schema 说明自动规则 | **已完成** |
| LH-28.3 | 真实回归 | 真实 Dart/Go/C/C++/Python/TS/Rust 无 path 自动选择通过；缺 gopls fail-closed；原显式 path 回归保持 | **已完成** |
| LH-28.4 | 收尾 | 任务卡/quality/README/AGENTS/roadmap/architecture/ADR、全量门禁、本地 commit、干净树 | **已完成** |

## 3. 明确不做

- 不改 `code_diagnostics` 的目录扫描/多 server 汇聚合（下一卡评估）；不增加新
  工具、不改变缺省 workspace symbol 的工具 schema 参数集合（只描述已有 path）。
- 不读工作区配置文件来定义 server command/args/settings；manifest 只决定内置/
  已配置 server 的选择。不自动安装/下载/常驻/后台索引。
- 不声称自动推断可理解所有项目布局；显式 path 始终可覆盖，多个 manifest 用固定
  优先级并记录在输出 `selection`。

## 4. 成本/安全/回滚

- 仅修改 `code_workspace_symbols` description 与 path schema 文本；记录字符差与
  回滚（revert feature commit）。manifest 探测仅 File.existsSync 根目录和
  `_walk` 有界搜索，不执行项目代码。
- seed 路径仍走 `_readTextFileForLsp` 的 containment/UTF-8 读取；不写文件；
  不改变 `_observedHashes`。结果仍 ≤12000/最大 max_items，query 仍 trim/≤300。
- 失败/权限/依赖/用户决策边界照旧停下并保留恢复点。

## 5. 交付结果

- **已落地**：`_resolveWorkspaceSymbolServer` 按根 manifest 固定优先级
  `pubspec.yaml→Dart`、`go.mod→Go`、`Cargo.toml→Rust`、Python manifests→
  Python、`tsconfig.json→TypeScript`、`compile_commands.json`/
  `CMakeLists.txt→C/C++`；全部缺失回退 Dart；manifest 命中但 server 不可用时
  fail-closed 不回退。非 Dart 自动从有界 `_walk` 的同扩展文件选 seed（相对路径
  浅→深、再字典序），读 text/hash；无匹配源文件 error 提示 path/添加文件。
  显式 path 最高优先并保持旧行为。输出新增
  `selection: explicit path|auto: <manifest>|default Dart (no recognized manifest)`。
- **成本/R1**：只改 `code_workspace_symbols` description 663→824 字符（+161）与
  path schema 文案；无新工具/常驻 prompt/资产/依赖；回滚 revert feature commit。
- **真实证据**（真实 server env 设置时执行）：Dart pubspec 默认旧测试 + selection
  断言；Go `go.mod` 自动 seed main.go（不是深层 broken/bad.go）返回
  Widget.Greet；C `CMakeLists.txt` + clangd 返回 Function add；Python pyright
  pyproject.toml 自动 seed main.py 返回 Function add；TypeScript tsconfig.json
  自动 seed src/main.ts 返回 Function add；Rust Cargo.toml 自动 seed src/main.rs
  返回 Struct Widget。缺 gopls 时自动 workspace symbols 返回
  `Go language server executable not found`（不回退 Dart）。显式 path 原测试保持；
  未新增测试函数（仍 220）。
- **全量门禁**：220 测试通过（domain 38、contracts 2、adapters 136、UI 26、
  app 18）、格式 117 文件 0 待改、架构 61 文件 0 违规、`flutter analyze` 无问题、
  `flutter build windows` Release 成功；无模型调用（0 tokens）、无新 pub 依赖/
  许可变化。
- **未验证/限制**：仅识别固定 manifest 文件名；多语言混合项目按固定顺序选择，
  不遍历每门语言，显式 path 可覆盖；自动 seed 只保证打开一个同扩展文件，server
  的索引/返回范围仍由其决定；`code_diagnostics` 非 Dart 仍只接受显式文件；
  其它平台/未安装 server 未验证。
- **回滚**：revert feature commit；显式 path 与缺失 manifest 时 Dart 默认保持。
  详见 quality §4.55。
- **本地提交（未 push/tag）**：`4246996` — `feat: auto-select language for
  workspace symbols`；本卡收尾文档另见随后 `docs: close LH-28 ...` 提交。
