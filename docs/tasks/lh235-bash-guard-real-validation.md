# LH-235 编程助手长程任务卡：Bash guard 后的真实 E2E 补证

> 状态：**已完成（2026-12-21）**。仅补证/文档：GitHub 网络恢复后重新临时
> 获取 bash-language-server 5.8.1 + shellcheck 0.12.0，在 LH-234 的缺依赖
> guard 生效后重跑真实 built-in Bash 回归，**2s 1/1 通过**；无代码/测试/依赖/
> 基线变更，临时目录已清理。

## 1. 背景与补证

- LH-234 加 guard 后试图重新下载临时 bashls+shellcheck 时 GitHub 连接重置/
  超时（curl exit35/28），当时明确未声称 post-guard 真实 E2E。本轮网络检查
  shellcheck release URL 返回 HTTP 302 后重试。
- 临时执行：`npm install --prefix /tmp/slh-bash-ls-5.8.1 --ignore-scripts
  --no-audit --no-fund bash-language-server@5.8.1`；临时下载官方 shellcheck
  v0.12.0 zip 并解压 `/tmp/slh-shellcheck-0.12.0/shellcheck.exe`。仅系统 temp。
- 实际运行（`packages/slh_adapters`）：PATH 前置临时 shellcheck 目录，
  `SLH_BASH_LANGUAGE_SERVER_PATH=<temp .../bash-language-server.cmd>`、
  `SHELLCHECK_PATH=<temp .../shellcheck.exe>`，执行既有
  `dart test test/code/multi_language_preset_servers_test.dart --name 'Bash built-in
  uses real bash-language-server and shellcheck diagnostics' -r expanded`
  → `00:02 +1: All tests passed!`。
- 证明：加 guard 后，真实依赖存在时 `_findExecutableOnPath('shellcheck',env)`
  命中、diagnosticsUnavailableReason 为 null，原合法0诊断/坏脚本真实
  SC1073/SC1010/SC1050/SC1072 路径未被阻断；结合 LH-234 缺依赖 dummy 测试，
  fail-closed（失败关闭）与正常放行两支都有证据。
- 临时 npm 目录/shellcheck目录已再次删除；未新增依赖/测试/代码改动；
  基线仍498（domain89/contracts2/adapters302/UI38/app67），format184/arch95。

## 2. 限制与回滚

- 仅单合法/坏 `.sh` fixture、Windows、临时外部工具；不代表所有 Bash 能力；无
  网络测试入仓。此前全量门已在 LH-234 对 guard 代码通过，本轮只做真实补证和
  文档，因此未再跑全量门。
- 回滚：移除本补证卡及 quality/README 补记即回 LH-234；无依赖/存储/schema迁移。

## 3. 验证与提交

- 文档提交（未 push/tag）：`5fe0c90` —
  `docs: record post-guard Bash diagnostics real rerun`；仅 docs/test补证，无生产
  变更，沿用 LH-234 的 498/format184/arch95 全量基线。
