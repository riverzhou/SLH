# LH-210 编程助手长程任务卡：Dockerfile/Containerfile 可信 LSP 预设与文件名路由

> 状态：**已完成（2026-12-21）**。新增内置 `dockerfile` 预设
> （`docker-langserver --stdio`，`SLH_DOCKERFILE_LANGUAGE_SERVER_PATH`）并让语言
> server 选择支持无扩展名的精确 basename（`Dockerfile`/`Containerfile`）；用临时
> 真实 `dockerfile-language-server-nodejs@0.15.0` 验证 symbols/diagnostics。

## 1. 目标与范围

- `packages/slh_adapters/lib/src/code/language_server_registry.dart`：
  - `LanguageServerSpec` 新增内置预设专用 `fileNames`（小写精确 basename →
    languageId，默认空）；`languageIdForPath(path)` 优先 fileNames 再 extension；
    `supportsPath(path)` 统一定义文件匹配；`serverForFile` 通过 supportsPath 选择。
  - 新 `_BuiltinPreset`：id `dockerfile`、display `Dockerfile`、command
    `docker-langserver`、args `['--stdio']`、languageIds `{'.dockerfile':'dockerfile'}`、
    fileNames `{'dockerfile':'dockerfile','containerfile':'dockerfile'}`、
    `SLH_DOCKERFILE_LANGUAGE_SERVER_PATH`、安装提示 npm
    `dockerfile-language-server-nodejs`。
- `language_server_client.dart`：didOpen 的 languageId 改用
  `server.languageIdForPath`，使无扩展名文件也拿到正确 languageId。
- `workspace_read_only_tools.dart`：显式/目录诊断过滤与 manifest 候选过滤改用
  `server.supportsPath`，不再按 extension-only 丢弃 Dockerfile/Containerfile。
  其他调用（explicit path / all_languages 的 `_languageServerForFile` 选择）走同一
  registry 选择路径自动受益；不新增可写操作。
- 文档/帮助：Dockerfile 仅作为内置可信预设，用户仍可用可信
  `SLH_LSP_SERVERS` 覆盖/补充；不新增 provider/依赖/权限/存储/prompt 字面量。
- 非目标：不提供 Docker 执行/构建/拉取/网络检查；不实现 extensionless 自定义
  server schema（`file_names` JSON 字段仍不允许）；不把 Dockerfile 自动 manifest
  选作全仓 workspace symbols 默认；不声称支持任意容器 DSL。

## 2. 测试与真实证据

- `multi_language_preset_servers_test.dart` 增 2 tests：
  1) 纯 registry 路由（无需 server 可执行）：`Dockerfile`、`path/to/containerfile`、
     `fixture.dockerfile` 选 dockerfile；`languageIdForPath` 为 `dockerfile`；
     `Dockerfile.dev` 不误配为 dockerfile；`.dockerfile` extension 映射保持。
  2) 条件真实 server 测试（`SLH_DOCKERFILE_LANGUAGE_SERVER_PATH` 或 PATH 有
     `docker-langserver` 才执行）：临时 `_fixture` Dockerfile/Containerfile；
     `code_symbols`（timeout30000）成功含 `Dockerfile symbol outline (LSP
     documentSymbol via docker-langserver`、`Function FROM/RUN/CMD`、file sha256，
     源文件 hash 不变；Containerfile 也成功含 FROM/RUN；合法 Dockerfile
     `code_diagnostics` 返回 `No diagnostics matched.`；把源改成
     `FRM alpine:3.20\nRUN echo hi\n` 后真实诊断返回2条
     `Unknown instruction: FRM` / `No source image provided with \`FROM\`` 且
     `server: Dockerfile (docker-langserver)`。
- 真实外部工具：仅在 temp 目录 npm 安装
  `dockerfile-language-server-nodejs@0.15.0`（`--ignore-scripts`），通过
  `SLH_DOCKERFILE_LANGUAGE_SERVER_PATH=<temp>/node_modules/.bin/docker-langserver.cmd`
  执行上述定向测试，1s 通过；包不加入 pubspec/lockfile/仓库。未设该 env 的全量套件
  测试按条件提前返回（counts as passed），实际真实证据由上述带 env 定向运行提供。
- adapters 284→286，总467→**470**；format180/arch92 不变。

## 3. 成本、限制、回滚

- 默认未配置 Dockerfile server 时该 preset 与其他内置 preset 一样只在 registry
  中存在且 executable=null；不会启动进程/新增工具 schema/提示 token。用户显式
  安装/设置路径后才有读取操作；`docker-langserver` 返回值全部是既有 untrusted LSP
  text/诊断解析。
- 限制：仅验证临时 Windows 的版本0.15.0与简单合法/非法 fixture；Dockerfile
  symbol kind 由 server 报为 Function（不重写语义）；未验证 Docker build/pull
  语义、所有语法/上下文指令、大文件/压力、其他平台；extensionless 仅内置
  Dockerfile/Containerfile，不开放 custom file_names；server 可用性缺省时诚实
  unavailable，不静默安装/下载。
- 回滚：移除 Dockerfile preset、fileNames/languageIdForPath/supportsPath 改动和
  对应测试/文档即可回 LH-209；无依赖/schema/存储迁移。

## 4. 验证与提交

- 定向：`dart format` 测试/生产文件0改；修改文件 `dart analyze` 无问题；
  `Dockerfile built-in routes...` 纯 registry 1/1 通过；带临时真实 server
  `SLH_DOCKERFILE_LANGUAGE_SERVER_PATH` 的 Dockerfile symbols/diagnostics 测试 1/1
  通过（真实 server 输出与诊断见 §2/quality §4.301）。
- 全量（默认 env，未设 SLH_* gates/server 路径；单次完整通过）：architecture92
  文件0违规、`flutter analyze` 无问题、format180 文件0改；domain87、contracts2、
  adapters286（默认包级配置 `dart test`）、UI38、app57，总计 **470** 测试；
  Windows Release 构建成功。
- 本地提交（未 push/tag）：`7dd4c9c` —
  `feat: add Dockerfile LSP preset with filename routing`；随后 docs 收尾提交。
