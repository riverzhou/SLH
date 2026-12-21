# LH-273 编程助手长程任务卡：已安装声明→审批激活租约的可信服务

> 状态：**已完成（2026-12-22）**。新增受信任库服务
> `InstalledCapabilityActivationService`，只从 `CapabilityManifestInstallStore.
> readInstalledManifest(id)` 取得重新校验的已安装 manifest，再调用既有
> `CapabilityActivationGate.activate` 审批；不执行/不注入/不写状态/不联网。

## 1. 实现与安全边界

- 新 adapters `capability_manifest_activation_service.dart` 并导出
  `slh_adapters.dart`：`InstalledCapabilityActivationService({required store,gate})`
  与 `activateInstalled(id,{scope=session,cancel})`：store读取返回null→直接null
  不调用审批；store抛FormatException（篡改/格式错误）原样传播且不调用审批；
  只有经 `readInstalledManifest` 校验的manifest才交给 gate；scope/cancel原样
  由 gate处理（默认session；manifest不允许的scope在gate前返回null）。
- 无新依赖/权限/存储格式/UI/模型工具/prompt/tool注入/真实插件执行；仍库
  primitive，无app wiring/真实 host。

## 2. 测试与限制

- 新 `capability_manifest_activation_service_test.dart` +2（adapters307→**309**、
  总526→**528**）：真实temp workspace manifest→store安装→service激活时未知id
  返回null无审批调用、task scope未在manifest session-only时null无调用；默认
  session经fake审批handler获批租约 active、request target=id@v2/actions含
  read:fixture/in-memory session lease、源文件字节不变。
- 篡改stored记录→service抛出FormatException且审批handler调用0。
- 定向该文件2/2通过；format/analyze无问题。限制：只读校验store+domain gate，
  无真实执行/注入/过期/宿主/UI/CLI wiring；仅Windows。

## 3. 验证与提交

- 全量（默认env，未设SLH_* gates/server路径；单次完整通过）：architecture106
  文件0违规、`flutter analyze`无问题、format205文件0改；domain95、contracts2、
  adapters309、UI48、app74，总计 **528** 测试；Windows Release成功（47.6s）。
- 本地提交（未 push/tag）：`5f32850` —
  `feat: activate verified installed declarations through approval gate`；随后 docs 收尾提交。

## 4. 提交

（待 docs commit 后填入 hash。）
