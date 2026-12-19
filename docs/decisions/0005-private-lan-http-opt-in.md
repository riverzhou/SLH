# ADR 0005：可信私有 LAN 的 Strata 明文 HTTP 显式 opt-in

- 状态：Accepted
- 日期：2026-12-20
- 相关：[ADR 0003](0003-provider-scope.md)、[本地模型配置卡](../config/models/local-qwen4-35b-a3b-strata.md)

## 背景

用户提供了本地 Strata 小模型端点 `$SLH_STRATA_BASE_URL`（OpenAI Responses
兼容、私有网段、无 TLS），要求 SLH 实测并写入配置。原 ADR 0003 与 gateway 校验
只允许 loopback 的明文 HTTP；直接拒绝该地址，无法完成本地 Qwen 第一阶段验证。
同时原有安全规则（云端/公网必须 HTTPS、凭据不落盘）仍必须保留。

## 决定

1. 默认规则不变：只允许 HTTPS，或 loopback (`localhost`/`127.0.0.1`/`::1`) 的 HTTP。
2. 新增**显式** opt-in `allowPrivateHttp`（app：`SLH_ALLOW_PRIVATE_HTTP=1`；quality
   runner：`--allow-private-http`）；仅在 opt-in 时额外允许私有/链路本地 IP 字面量
   （RFC1918 IPv4、169.254/16、IPv6 ULA `fc`/`fd`、link-local `fe80:`）的明文 HTTP；
   不做 DNS 解析、不接受公网 HTTP、不接受 URL 里的凭据/query token。
3. 该 opt-in 仅用于本地 Strata profile；启用时按本地端点处理（loopback/私有：
   子代理强制关闭；thinking 默认关闭，可用 `SLH_THINKING=1` 或 reasoning effort
   显式开启）。`STRATA_API_KEY` 只作为本地端点（loopback 或显式私有网段）的凭据
   回退环境变量，不用于云端。
4. `reasoningEffort` 由 `SLH_REASONING_EFFORT` 配置（`max`→`xhigh`，`off`→`none`），
   本地模型实际映射以用户提供/实测为据；不改变普通请求的默认。
5. 文档明确风险：明文 HTTP 的 Authorization 可被同 LAN 窃听；只在可信 LAN 上显式
   开启，后续优先迁移 HTTPS/隧道；不允许把公网 HTTP 端点或真实 key 写进配置卡。

## 后果

- 本地 Qwen/Strata 可以在当前环境接入与测试；云端仍必须 HTTPS；默认未 opt-in 时
  现有拒绝逻辑不变，并有测试锁定（未 opt-in 的 LAN URL bootstrap 返回 null）。
- 需要修改 gateway 校验/构造函数、bootstrap、quality runner 参数与配置文档；
  loopback/私有端点不再开启云端子代理，避免误把 LAN 当云端。
- 未来若增加域名形式的本地端点，需另外设计（明确解析到私有地址/防 rebinding），
  不通过本次简单放开。

## 重审条件

本地 Strata 支持 HTTPS/可信隧道、跨 LAN/远程访问、非私网主机、或需要 DNS 名称时
重新评估；一旦发现凭据可能跨不可信网络暴露，默认关闭该 opt-in 并重新设计。
