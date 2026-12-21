# LH-182 调查记录：Markdown 服务器未满足通用只读契约，未启用并回滚

> 状态：**调查完成，未实现**。真实 vscode-markdown-language-server 在现有通用
> symbols/diagnostics 路径上失败/超时；未加入 registry。

## 证据

- temp `vscode-langservers-extracted` 自带 `vscode-markdown-language-server --stdio`；
  临时尝试 registry markdown preset（`.md/.markdown`，SLH_MARKDOWN_LANGUAGE_SERVER_PATH）
  后真实 guide.md 探针：
  - `code_symbols` error=true：`LSP textDocument/documentSymbol failed: Request
    textDocument/documentSymbol failed with message: Cannot read properties of null
    (reading 'filter')`；
  - `code_diagnostics` error=true：`Markdown language server timed out after
    30000ms; the server was stopped`。
- 该server不满足既有统一只读契约/超时预算，不能通过弱化测试或把错误当成功接入。
- 已 `git restore` registry 的试验 preset；无新生产/测试改动。

## 处置

- 不启用 Markdown preset，不宣称支持 Markdown。
- 后续若接入需单独研究其初始化/能力协商/超时与真实兼容性，不能在现有带病路径上
  隐藏错误；保持外部 trusted custom registry 由用户自担行为，不把该server列为内置。
- 当前基线 LH-181：375 tests/format151/arch80/Windows Release成功；
  F#试验见 LH-179，YAML完成见 LH-180。
