# LH-183 编程助手长程任务卡：PHP Intelephense 真实语言服务器预设

> 状态：**已完成（2026-12-21）**。新增PHP可信preset；temp真实intelephense@1.18.5
> symbols/diagnostics证据，外部工具非项目依赖。

## 1. 生产

- registry新增php preset：id php/displayName PHP/command intelephense/
  args ['--stdio']/`.php:php`/env `SLH_PHP_LANGUAGE_SERVER_PATH`；
  installHint npm i -g intelephense。
- 复用统一只读/预算/超时/清理；无新工具/schema/依赖/锁文件/运行时联网；format151/
  arch80不变。外部Intelephense许可/安装由用户自行确认，本项目不随包/vendor。

## 2. 真实测试

- 新test `PHP built-in uses real intelephense for symbols and diagnostics`：
  fixture Counter.php含class Counter/public function add(int $a,int $b):int；
  `code_symbols`真实PHP outline/Class Counter/Method add container=Counter/
  Variable $a container=add/file sha；`code_diagnostics` PHP server/No diagnostics/
  server PHP(intelephense)；fixture未改。env指向temp .cmd，真实passed（缺则skip）。
- 新增1 test：adapters261→**262**，总375→**376**；format151/arch80不变。

## 3. 成本/风险/回滚

- 外部intelephense@1.18.5仅temp npm install slh-ls-tools-php；非repo依赖；
  temp安装有install-scripts warning，未approve脚本，仅用于本机验证。外部许可/版本
  不归项目所有；未验证真实PHP项目/composer/hover/错误诊断/format/rename/completion/
  其它平台/模型；仅symbols+零诊断正常session。
- 回滚移除preset/test/docs恢复LH-181。

## 4. 验证/提交

- 全量（temp真实web+YAML+C#+Bash+PHP servers env）结果见quality §4.253。
- 本地提交（未push/tag）：`<LH183_FEAT_HASH>` —
  `feat: add PHP language server preset`；随后docs收尾。
