# LH-287 编程助手长程任务卡：多能力声明逐 id 审批/无部分 context 回归

> 状态：**已完成（2026-12-22，仅 test）**。扩展 CLI capability helper 测试：
> 两个已安装声明按输入顺序分别出现审批文案，全同意后 context 同时渲染两项；
> 第二个拒绝时返回 null，不产生部分 context。

## 1. 测试内容

- 扩 `apps/slh_app/test/cli_capability_activation_test.dart` +1（app78→**79**、
  总533→**534**）：临时 workspace 安装 `cli.capability.alpha` 与
  `cli.capability.beta` 两个 manifest；`ids:['beta','alpha']` + readLine队列
  `['y','y']` → context.render 包含两个 id@v2，writes中“能力声明启用审批”标题
  恰2次；同一 store 再以 `['y','n']`→返回 null，writes含“未获批准或不可启用”。
- 无生产/依赖/权限/存储/执行/网络变化；仍仅声明型 prompt 片段内存租约。

## 2. 验证与限制

- 定向该文件5/5通过；format/analyze无问题；format207/arch107不变。
- 限制：只验证 helper 的顺序审批/无部分返回；未做真实交互终端子进程/模型请求
  结合多id/桌面走查；无执行/工具。
- 回滚：移除新增test/本卡/quality记录即回LH-286；无迁移。
- 全量（默认env，未设SLH_* gates/server路径；单次完整通过）：architecture107
  文件0违规、`flutter analyze`无问题、format207文件0改；domain95、contracts2、
  adapters310、UI48、app79，总计 **534** 测试；Windows Release成功（4.5s）。
- 本地提交（未 push/tag）：`a6340a6` —
  `test: cover multiple capability approvals without partial context`；随后 docs 收尾提交。

## 3. 提交

（待 docs commit 后填入 hash。）
