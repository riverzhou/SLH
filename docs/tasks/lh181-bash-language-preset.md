# LH-181 编程助手长程任务卡：Bash/Shell 真实 bash-language-server 预设

> 状态：**已完成（2026-12-21）**。新增 Bash/Shell preset；temp真实
> bash-language-server@5.8.1 symbols/diagnostics证据，外部工具非仓库依赖。

## 1. 生产

- language_server_registry新增bash preset：id bash/displayName Bash/Shell/
  command bash-language-server/args ['start']/`.sh:shellscript,.bash:shellscript`/
  env `SLH_BASH_LANGUAGE_SERVER_PATH`；installHint npm i -g bash-language-server。
- 复用通用LSP合约/预算/清理；无新工具/schema/依赖/锁文件/网络运行时；format151/
  arch80不变；不把可执行发现当随包能力。

## 2. 真实测试

- 新test `Bash built-in uses real bash-language-server for symbols and diagnostics`：
  temp greet.sh含greet()/local name/printf/greet world；checkout symbols outline/
  Function greet/Variable name/file sha；diagnostics Bash/Shell server/No diagnostics/
  server name；fixture未改；env指向temp .cmd；真实1s通过（缺则skip）。
- 新增1 test：adapters260→**261**，总374→**375**；format151/arch80不变。

## 3. 成本/风险/回滚

- 外部bash-language-server@5.8.1仅npm temp slh-ls-tools-bash；不在repo/不新增依赖。
  shell语言服务器可能读取系统shellcheck/scripts配置；未验证其它版本平台/真实项目/
  ShellCheck错误诊断/全部LSP动作/模型A/B；不能宣称所有语言完备。
- 后续探针：本机无ShellCheck环境，broken.sh(`if then`)经真实bash-language-server
  仍返回`No diagnostics matched.`；因此现有证据只覆盖valid symbols/空诊断正常会话，
  不宣称Bash语法/ShellCheck错误检出。测试尝试已回滚。
- 回滚移除preset/test/docs恢复LH-180。

## 4. 验证/提交

- 全量（temp真实JSON/CSS/HTML/YAML/C#/Bash servers env）：结果记 quality §4.250。
- 本地提交（未push/tag）：`07d6498` —
  `feat: add Bash language server preset`；随后 docs 收尾。
