# LH-179 调查记录：F# FsAutoComplete preset 不安全，未启用并回滚

> 状态：**调查完成，未实现**。未提交 F# preset 或临时 state-dir launcher改动。
> 原因是真实探针发现源文件可能被外部语言服务器删除，绝不把该工具接入只读LSP
> 工具链。

## 尝试与证据

- 本机 `dotnet tool install --tool-path <系统temp>/slh-ls-tools-fsharp
  fsautocomplete --version 0.88.3`；外部工具只在系统temp，非repo依赖。
- 先做最小 F# project（probe.fsproj net11.0 + Library.fs namespace Probe/module Math/
  let add）并通过测试性prep加 `--state-directory` 每调用独立系统temp目录，试图
  防止FsAutoComplete写工作区状态。
- 首次未restore探针：code_symbols error `Couldn't find ...Library.fs in
  LoadedProjects...`，diagnostics 30000ms timeout；但探针源码文件仍在根。
- 随后在探针内运行 `dotnet restore <fixture>`（exit 0）生成obj/project.assets.json；
  再次调用symbols/diagnostics仍 error/timeout；**调用后目录列表不再包含原来写入
  的Library.fs**（只剩obj元数据与probe.fsproj）。根因未定位，但无法排除
  fsautocomplete删改源文件的行为；任何只读代码工具都不应冒此风险。
- `fsautocomplete` 外部 temp安装未成为项目依赖；可人工删除该temp目录。没有把
  它加入任何公开或hidden注册表清单。

## 处置

- 用 `git restore` 还原 `language_server_registry.dart` 与
  `language_server_client.dart` 的全部试验改动（F# preset/placeholder/
  ephemeralStateDirectory/launcher helper）；工作树恢复 HEAD `176564d`。
- 当前不做 F#内置、不声称为支持F#，不保留未使用抽象/死代码。
- 后续如再尝试F#：先选经过审计的server/版本，在一次性隔离系统中证明不会删改
  workspace文件，或禁止workspace本地项目构建；需完整只读副作用证据后才能接入。

## 当前基线

无生产/测试/依赖变化；最近绿色 LH-178：**374 tests／format151／arch80／Windows
Release成功**（quality §4.244/4.245）；文档记录见 quality §4.246。
