# ADR 0001：以 pub 精确版本消费 agentic_harness

- 状态：Accepted
- 日期：2026-12-19
- 决策者：项目用户，采纳结对开发建议
- 相关：[设计原则](../design-principles.md)、[架构](../architecture.md)、
  [路线图](../roadmap.md)

## 背景

`agentic_harness` 是 SLH 的地基依赖。项目纪律既要求把它当作可直接使用的纯 Dart
依赖，又要求“随时可以 fork 自维护”。曾评估是否把它作为 Git submodule 放进本仓库，
以便随时看到或修改源码。

上游是单人维护的小项目，但代码与测试质量高；SLH 的防火墙已经把它隔离在
`slh_adapters` 内。第 1 步只确认消费方式，不引入依赖，具体版本在第 3 步对照实际
API 后决定；第 3 步实际核对并锁定的版本是 **2.2.0**。

## 决定

1. **不用 Git submodule。** 使用 pub.dev 上真实发布版本的 hosted 依赖，在
   `packages/slh_adapters/pubspec.yaml` 写精确版本，不用 `^` 或其他范围；第 3 步
   已锁定 `agentic_harness: 2.2.0`。
2. 提交仓库根 `pubspec.lock`，使解析版本与校验和可复现。
3. 只有 `packages/slh_adapters/lib/src/harness/` 可以导入 `agentic_harness`，其类型
   不得出现在 SLH 的公开 contracts、领域对象、UI 或 app 中。
4. 不修改上游源码，不在 pub cache 中打补丁，不靠 `dependency_overrides` 长期掩盖
   版本问题。每季度对照上游 changelog 复核实际用到的 API。

## 理由

- pub 精确版本 + lockfile 符合项目“精确版本锁定”的明文纪律，已经提供版本与内容
  校验；submodule 锁的是 Git commit，不是 pub 版本，还给克隆、CI 和多端构建增加
  初始化步骤。
- Dart 的依赖解析、离线缓存和升级流程已经解决依赖分发。submodule 不会自动带来更好
  的可复现性，反而要求团队维护另一套初始化/更新纪律。
- 防火墙使上游变化的爆炸半径限制在 adapter 层。是否需要 fork 由“确实要改上游
  代码”触发，不应提前把源码放进每个开发者的工作树。
- 如果只是需要阅读源码，pub cache 或单独 clone 就够了，不必让它成为主仓库的 Git
  子模块。

## 后果

- 开发者只需在仓库根运行 `flutter pub get`，不需要 `git submodule update`。
- 第 3 步已核对实际上游版本/API，不能凭记忆填写版本；实际锁定为 2.2.0。
- 上游变更不能由开发者直接在主仓库内改一行“顺手修掉”；任何补丁必须经过 adapter
  和下面的 fork 流程。
- 本地依赖目录的状态不影响提交，lockfile 是提交的单一事实来源。

## 需要 fork 或改动时的路径

只有遇到必须修改上游的缺陷或接口缺口时才触发，并先向用户说明：

1. fork 上游并保留 MIT 许可与来源说明。
2. 在 fork 中做最小补丁，打 tag 并运行上游测试及 SLH adapter 契约测试。
3. 优先发布到可锁定版本的 hosted 来源，或使用固定到 fork tag/commit 的依赖声明；
   不接受浮动分支。依赖来源变化更新本 ADR 或新增 ADR，并同步真实版本。
4. 仍然只在 `packages/slh_adapters/lib/src/harness/` 内导入，不把 fork 的类型带进
   contracts/domain/UI。
5. 如果上游恢复维护且修复已发布，再评估回到 pub 精确版本。

## 重审条件

- 上游超过维护预期且必须维护私有补丁；
- pub 发布流程无法提供可接受的版本；
- 构建环境被要求完全离线或 vendoring；
- 上游许可证、发布来源或 API 使用方式发生实质变化。

重审仍不默认回到 submodule；至少先比较 fork 的 hosted 包、固定 Git 引用与 path
依赖，并记录取舍。
