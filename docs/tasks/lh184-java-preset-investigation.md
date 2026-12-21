# LH-184 调查记录：npm JDT LS 在现有有界会话内启动超时，Java 预设未启用

> 状态：**调查完成，未实现**。临时安装/探针后已git restore；无Java内置preset。

## 证据

- Windows已有Java（Zulu25）、Node；temp `npm install --prefix .../slh-ls-tools-java
  @vscjava/java-language-server@0.1.2 @vscjava/java-ls-config-win32@0.1.1`；postinstall
  allowScripts warning，未approve脚本。jdtls --version显示选择Zulu java。
- 临时registry java preset（jdtls --stdio，.java→java，SLH_JAVA_LANGUAGE_SERVER_PATH）
  对简单Counter.java：
  - code_symbols timeout45000ms；diagnostics timeout45000ms；
  - 调高探针timeout后code_symbols报告timeout60000ms（工具上界），diagnostics
    timeout120000ms；没有符号/诊断返回；根文件仍只有Counter.java，无删改。
  - 未出现有效成功证据，JDT LS可能未完成workspace初始化或wrapper默认配置限制；
    不应把超时接入普通用户工具或突破既有超时预算。
- 已git restore registry；`tasklist`检查无残留java；无生产/测试/依赖变化。

## 处置

- 不启用Java preset，不宣称支持Java；后续需单独研究jdtls安装/workspace/data目录/
  首个请求分析屏障/超时成本，并用更长受控首-range索引或适配策略另卡验证；
  不能用无限等待/静默丢超时绕过。
- 当前基线LH-183：376 tests/format151/arch80/Windows Release成功；
  F#/Markdown调查分别见 LH-179/LH-182。
