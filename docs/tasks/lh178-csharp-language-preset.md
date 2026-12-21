# LH-178 编程助手长程任务卡：C# 真实 csharp-ls 内置语言服务器预设

> 状态：**已完成（2026-12-21）**。新增内置C# preset；通过temp安装的
> csharp-ls 0.30.0真实symbols/diagnostics/hover证据。外部工具不属于项目依赖。

## 1. 生产

- language_server_registry `_builtinPresets`新增：
  - id `csharp`，displayName `C#`，command `csharp-ls`，args []，
    `.cs: csharp`，环境覆盖 `SLH_CSHARP_LS_PATH`；
  - installHint `dotnet tool install -g csharp-ls`。
- 复用既有通用LSP能力/policy/timeout/清理/只读边界；不从workspace读命令、
  无新增包/锁文件/网络调用；无新工具/schema/R1；format151/arch80不变。

## 2. 测试

- 新真实test `C# built-in uses real csharp-ls for symbols, diagnostics and hover`：
  `_presetAvailable`缺失skip；fixture `probe.csproj`(net11.0 Library)与
  Counter.cs `class Counter`/`Add(int,int)`；
  - code_symbols：C# symbol outline/Class Counter container=Probe/
    Method Add(int a, int b) detail=int Counter.Add(int a, int b)/file sha256；
  - code_hover at 5:30：C# hover/Represents a 32-bit signed integer.；
  - code_diagnostics：C# language server diagnostics/No diagnostics matched/
    server: C# (csharp-ls)；
  - fixture仍含public class Counter。
- 本机 `dotnet tool install --tool-path <systemTemp>/slh-ls-tools-dotnet csharp-ls
  --version 0.30.0` 仅装到系统temp（不在repo/非项目依赖）；目标进程
  `SLH_CSHARP_LS_PATH` 指向temp csharp-ls.exe；真实测试7s通过（非skip）。
- 新增1 test：adapters259→**260**，总测试373→**374**；format151/arch80不变。

## 3. 成本/风险/回滚

- C#只有可信可执行存在时进入可用servers；缺失不注入/不自动下载；每server
  沿用既有进程/请求/超时/清理预算；无新权限/存储/网络调用。
- 本机temp安装不是随包能力；未测试其它csharp-ls/.NET版本/解决方案大项目/
  NuGet还原/诊断错误/rename/format/真实模型；只symbols/no-diagnostics/hover证据。
- 回滚移除preset/test/docs恢复LH-177。

## 4. 交付结果/验证

- 生产：C#可信LSP preset。
- 全量（环境变量指向temp servers）：**374测试**通过
  （domain49/contracts2/adapters260/UI38/app25）、format151、架构80文件0违规、
  flutter analyze无问题、Windows Release成功。
- 文档：README/AGENTS/roadmap/quality §4.244/本卡（architecture可后续同步）。
- 本地提交（未push/tag）：`<LH178_FEAT_HASH>` —
  `feat: add C# csharp-ls language server preset`；随后
  `docs: close LH-178 C# preset batch`。

## 5. 未验证与后续

- 仅Windows本机temp csharp-ls0.30.0/.NET11；未验证其它平台/版本/真实大型项目/
  完整编辑或错误诊断/真实模型；通用多语言仍需更多真实服务器/检查器证据，
  不宣称全部语言完备；目标active。
