# LH-177 编程助手长程任务卡：新增 JSON／CSS-LESS-SCSS／HTML 真实内置语言服务器预设

> 状态：**已完成（2026-12-21）**。按通用多语言目标，registry新增3类真实
> language server预设（不改硬编码工具，不用SDK库，只通过既有LSP工具契约）。
> 外部工具为temp安装的vscode-langservers-extracted@4.10.0，未成为仓库依赖。

## 1. 生产

- `packages/slh_adapters/lib/src/code/language_server_registry.dart` `_builtinPresets`
  新增：
  - JSON：id json/displayName JSON/command `vscode-json-language-server`
    args `--stdio`/`.json:json,.jsonc:jsonc`/env `SLH_JSON_LANGUAGE_SERVER_PATH`；
  - CSS：id css/displayName `CSS/SCSS/LESS`/command `vscode-css-language-server`
    args `--stdio`/`.css:css,.scss:scss,.less:less`/env `SLH_CSS_LANGUAGE_SERVER_PATH`；
  - HTML：id html/displayName HTML/command `vscode-html-language-server`
    args `--stdio`/`.html:html,.htm:html`/env `SLH_HTML_LANGUAGE_SERVER_PATH`。
  安装提示 `npm i -g vscode-langservers-extracted`；无新包/锁文件/源码依赖/
  网络运行时调用；仍只从可信命令解析/env override，不从workspace读command。
- 复用现有通用LSP只读/有界契约；无新工具/schema/R1常驻文本/权限；format151/
  arch80不变。新语言是否可用仍由可信command发现/显式env path决定，缺失不注入，
  不等于“所有语言已验证”。

## 2. 测试与真实证据

- 新真实test `JSON, CSS and HTML built-ins use real language servers for symbols
  and diagnostics`：
  - `_presetAvailable`尊重env override；缺失才skip；
  - temp fixture data.json/name/count、style.css/.button、index.html/button#go；
  - 每语言code_symbols返回对应outline/声明/file sha256；code_diagnostics返回
    对应server诊断头/No diagnostics matched/paths/server；
  - 夹具文件未改；
- 本机为验证将 `vscode-langservers-extracted@4.10.0` 安装到系统temp目录
  `slh-ls-tools`（不在仓库/不在项目依赖/未提交）；设置三个SLH_*路径只在本轮
  测试进程。定向通过，全量真实测试本次实际执行而非skip。
- 新增1 test：adapters258→**259**，总测试372→**373**；format151/架构80不变。

## 3. 成本/风险/回滚

- 3 presets仅在对应可信可执行存在时进入可用servers；默认不安装/不下载/不联网；
  每server进程/请求仍沿用既有预算/timeouts/清理；无新权限/存储。
- 若系统无vscode-langservers-extracted，测试skip且工具按不可用处理；本机temp
  install不是随包能力。只验证了symbols+无诊断正常session；未验证hover/completion/
  format/rename/codeActions或CSS/HTML语义错误诊断/Schema下载（可能联网）等。
- 回滚移除3 _BuiltinPreset/test/taskcard/docs恢复LH-176。

## 4. 交付结果/验证

- 生产：JSON/CSS(SCSS/LESS)/HTML可信LSP presets。
- 全量（环境变量指向temp servers）：**373测试**通过
  （domain49/contracts2/adapters259/UI38/app25）、format151、架构80文件0违规、
  flutter analyze无问题、Windows Release成功；日志未入库。
- 文档：README/AGENTS/roadmap/quality §4.242/本卡（architecture后续同步）。
- 本地提交（未push/tag）：`<LH177_FEAT_HASH>` —
  `feat: add JSON CSS HTML language server presets`；随后
  `docs: close LH-177 web language presets batch`。

## 5. 未验证与后续

- 仅Windows本机temp server 4.10.0、symbols+no-diagnostics正常证据；未验证其它版本/
  平台/真实项目Schema/联网行为/hover/completion/edit/诊断错误/模型A/B；所有语言
  仍需生态扩展与真实测试，不声称完备。Windows-first CUA/工程深化待续。
