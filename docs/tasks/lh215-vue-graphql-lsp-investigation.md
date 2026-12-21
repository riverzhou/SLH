# LH-215 调查记录：Vue/GraphQL language server 未接入内置

> 状态：**调查完成，未接入、无生产/测试改动**。`@vue/language-server@3.4.4`
> 真实 symbols/diagnostics 调用 30s 超时；`graphql-language-service-cli@5.0.0`
> 虽能 stdio 启动但 0 symbols、坏 query 无诊断。不写带病 preset、不弱化断言。

## 1. 候选证据

### Vue（@vue/language-server 3.4.4，MIT）

- temp npm `--ignore-scripts` 安装；bin `vue-language-server`；package peer
  `typescript` 自动安装为 temp 的 6.0.3；README 文档 `--stdio` 启动。
- 通过可信 `SLH_LSP_SERVERS` temp 配置临时 registry：`.vue`→`vue`、args
  `['--stdio']`，简单 SFC：
  ```
  <script>
  export default {
    data() { return { count: 0 } },
    methods: { increment() { this.count += 1 } }
  }
  </script>
  <template><button @click="increment">Count: {{ count }}</button></template>
  ```
- 真实 `code_symbols`（timeout_ms30000）error=true：
  `Vue symbol outline failed: Vue language server timed out after 30000ms; the server was stopped.`
  `code_diagnostics` 对同一 SFC 同样 timeout30000ms；写坏 `<script> const broken = ;`
  再 diagnostics 仍 timeout30000ms。未得到真实 symbols/diagnostics 成功证据。
  未继续猜测根因/不修改超时契约；不加入内置，待后续单独研究其握手/tsdk/项目依赖。

### GraphQL（graphql-language-service-cli 5.0.0，MIT）

- temp npm `--ignore-scripts` 安装；bin `graphql-lsp`；默认 `--method node` IPC，
  显式 `['server','--method','stream']` 通过 stdio 运行；临时可信 custom
  `.graphql`→`graphql`。
- schema `type Query { hello: String! user(id: ID!): User } type User...` 真实
  `code_symbols` isError=false 但 `No document symbols returned.`；
  diagnostics isError=false + `No diagnostics matched.`。
- query 文件合法 `query GetUser {...}` 与明显非法 `query Broken { user( {` 均
  symbols 0、diagnostics `No diagnostics matched.`（验证最后一次 server 约1.2s）；
  对 coding assistant 来说没有可用符号/错误信号，不满足接入验证目标。

## 2. 处置

- 不加入 built-in Vue/GraphQL preset；不改 registry/工具/依赖/pubspec/测试；
  不把“启动成功”当“能力可用”。已清理 temp 安装与探针服务进程（无残留匹配）。
- 本轮无代码/测试改动，不重跑全量代码门；最近完整基线仍为 LH-214 的
  **474 测试**（domain87/contracts2/adapters289/UI38/app58）、format180/
  arch92、Windows Release 成功。没有新的质量/全语言宣称。
- 后续如需接入，需单独解决 Vue server 的启动/握手/tsdk/项目依赖兼容，或为
  GraphQL 配置真实.schema/diagnostics 流程并拿到非空真实证据，再写任务卡。
