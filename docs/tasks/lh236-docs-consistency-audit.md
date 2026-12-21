# LH-236 编程助手长程任务卡：近期能力/文档一致性审计

> 状态：**已完成（2026-12-21）**。仅文档审计/修正，无生产或测试代码改动。
> 核对最新基线与跨轮限制，修复 `AGENTS.md` 一个失效 ADR 相对链接，并给 LH-233
> 的历史限制补上 LH-234 guard 后续说明。

## 1. 审计范围与结果

- 核对 `README.md` / `AGENTS.md` / `docs/roadmap.md` 的当前基线：统一为
  **498 测试**（domain 89 / contracts 2 / adapters 302 / UI 38 / app 67）、
  format 184 文件、arch 95 文件；与 LH-234 全量门通过结果一致。
- 搜索近期文档中 `待本轮`/`待 LH-… 全量`/`（待…填入`/`见紧随的收尾`
  等未结占位：0 处；历史章节中的 497/301 计数仍标明为当轮/历史，不是当前基线。
- 本地 Markdown 链接审计（README/AGENTS/roadmap/quality + docs/tasks/lh23*.md，
  跳过 http/https/mailto/纯锚点）检查 126 个链接，发现 1 个失效：
  `AGENTS.md` 的 ADR 0010 相对链接原指向不存在的
  `decisions/0010-c4-controlled-input-proposal.md`，应为
  `docs/decisions/0010-c4-controlled-input-proposal.md`（实际文件存在）。
  已最小修正；修复后重新链接检查 0 missing（新增 LH-236 的链接也包含）。
- 跨轮语义：LH-233 task/quality §4.324 的“未加运行时 guard”描述的是当轮状态，
  但容易被当前读者误解为现状；已追加“后续对齐：LH-234 已补可信内置 Bash
  preset 缺 shellcheck 时 fail-closed guard（不自动安装/不执行用户脚本）”。
  LH-234/235 的限制、补证与 commits 与文件事实一致；无功能基线改变。

## 2. 限制、验证与提交

- 仅 docs/links 审计，未运行全量门（沿用 LH-234 全量门通过的 498/format184/
  arch95 基线）；不改依赖/schema/存储/生产行为。
- 回滚：撤销 AGENTS 链接修复/LH-233 后续对齐/本卡与 quality 记录即回 LH-235。

## 3. 验证与提交

- 文档提交（未 push/tag）：`678ce35` —
  `docs: fix recent links and historical guard notes`；无生产/测试代码改动，沿用
  LH-234 的 498/format184/arch95 基线。
