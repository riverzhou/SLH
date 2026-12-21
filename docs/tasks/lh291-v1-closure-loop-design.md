# LH-291 编程助手长程任务卡：v1 内部候选版收尾闭路设计

> 状态：**设计完成，等待用户确认范围/冒烟方式后执行**（2026-12-22，仅 docs）。
> 核心交付：[docs/v1-closure-loop.md](../v1-closure-loop.md)。

## 1. 交付

- 定义 v1 = **Windows-first Internal RC**：冻结当前已有 C1–C5 与 C6 仅声明型
  prompt 片段能力（显式 opt-in）；不含 tool 模板/插件代码执行/子进程/FFI/网络/
  跨平台/安装包发布。
- 闭路：G0 范围冻结→G1 同一 HEAD 全量门（**534** tests、format207、arch107、
  analyze、Windows Release）→G2 CLI/制品哈希/loopback 冒烟→G3 用户约10分钟
  真实 Windows 桌面手动冒烟→G4 P0/P1 最多2轮小修+回归→G5 最终全量门+验收记录
  `docs/releases/v1.0-rc-acceptance.md`+本地 commit 后停止。
- 明确阈值：P0/P1 必须闭环；P2/P3 进已知限制/backlog 不阻塞；Computer Use 之前
  超时且没有 真实桌面/交互终端 E2E，必须如实记录，不能把测试冒充人工冒烟。
- 时间盒：预计2–3短轮，到第100轮前后仍未满足G5就如实报告，不为凑200轮续写功能。

## 2. 验证与下一步

- 仅 docs，无源码/测试/依赖改动；沿用基线 534/format207/arch107 未重跑全量门。
- 下一步需要用户确认：①v1=内部候选版范围冻结；②是否方便做 G3 手动冒烟（否则
  接受“桌面人工验收未验证”）；③收尾后仅本地 commit、不 push/tag。

## 3. 提交

- 文档提交（未 push/tag）：`f968f86` —
  `docs: define v1 internal release candidate closure loop`；随后 docs 收尾提交。
