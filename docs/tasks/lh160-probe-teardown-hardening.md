# LH-160 编程助手长程任务卡：Windows 真实探针 teardown 进程树清理加固

> 状态：**已完成（2026-12-21）**。仅测试/文档（生产/R1/schema/依赖不变）：
> 针对round96/97资源耗尽时发现的探针遗留风险，`_stopProbe`改为Windows taskkill.exe
> `/PID <dart launcher> /T /F`终止整棵实测fixture树（崩溃/超时路径也清子dartvm），
> 其它平台fallback process.kill；新增真实teardown回归验证窗口消失。

## 1. 改动

- `packages/slh_adapters/test/code/desktop_input_tools_test.dart` `_stopProbe`：
  - Windows: `Process.run('taskkill.exe',['/PID','pid','/T','/F']).timeout(5s)`；
    进程已退出/调用异常忽略，随后以`probe.process.exitCode.timeout(5s,onTimeout:-1)`
    和100ms等待为权威收尾；
  - 非Windows fallback `probe.process.kill()`；
  - 目的：及时清掉dart launcher子dartvm，降低失败路径遗留probe占资源风险；
    不触碰其它PID，不使用未经核对的全局kill。

## 2. 测试

- 新真实Windows test `probe teardown terminates the real fixture process and window`：
  start probe→hwnd有效`win32.isCurrentTopLevelWindow==true`→`_stopProbe`→exitCode
  完成非空→等300ms→isCurrentTopLevelWindow(hwnd)==false；teardown防重复安全；
  定向passed。相邻真实toggle UIA测试重跑passed验证新stop不破坏后续用例。
- 新增1 test：adapters256→**257**，总测试370→**371**；format151、架构80不变。

## 3. 成本/风险/回滚

- 仅测试helper；无生产变更/新依赖/新权限；taskkill只作用于本次start得到的PID树。
- 限制：只Windows真实fixture；其它平台fallback未实测；不能保证恶意卡死/OS拒绝
  taskkill时绝对清理；极端资源耗尽仍可能失败（历史§4.198/§4.199保留）。
- 回滚恢复process.kill并移除新test/docs。

## 4. 交付结果/验证

- 测试：更强teardown + 真实窗口消失回归。
- 全量：**371 测试**通过（domain49/contracts2/adapters257/UI38/app25）、
  format151、架构80文件0违规、`flutter analyze`无问题、Windows Release成功。
- 文档：README/AGENTS/roadmap/quality §4.205/本卡。
- 本地提交（未push/tag）：`<LH160_FEAT_HASH>` —
  `test: harden Windows probe teardown process tree cleanup`；随后
  `docs: close LH-160 probe teardown hardening batch`。

## 5. 未验证与后续

- 仅Windows自建fixture；其它平台/持续资源压力/OS taskkill权限拒绝/整体并发资源
  调度未验证；不能把本轮当timeout根因彻底解决或整体完成；Windows-first CUA/
  工程深化待续。
