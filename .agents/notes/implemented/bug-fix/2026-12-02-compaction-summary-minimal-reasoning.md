# Agent Note: 摘要请求固定使用最小思考强度

Status: implemented

## Problem

Apelin 在思考较长时显示 `Reconnecting…`。CCX rawlog 显示失败请求是 `kwwk-compaction-summary`，`reasoning.effort=high`，上游只输出 `response.reasoning_summary_text.delta`，没有 `response.completed`、正文或工具调用；CCX 因「无有效输出」补发 `response.incomplete`，kwwk 把它当流重试。降低同一批请求的思考强度后即可正常完成。根因在 Apelin 侧，CCX 只是放大器。

## Decision

`AgentSession.swift` 的 `liveStreamFn` 对非会话请求（摘要）固定 `options.reasoning = .minimal` 并清空 `thinkingBudgets`；原生压缩 `liveNativeCompaction` 同样使用 `.minimal`。`CompactionTests.swift` 断言摘要请求使用最小强度。会话自身的强度不受影响。

## 笔记树审计

检索 `.agents/notes/` 无同主题笔记；与 [定制总览](../architecture/2026-12-02-fork-customization-inventory.md) 互链。CCX 侧没有本仓库内的笔记。

## Alternatives considered

### Why not 在 CCX 网关放宽「无有效输出」判断？

放宽网关判断能让这类请求立刻返回。但问题源头是 Apelin 用会话思考强度发起摘要请求，且用户不能控制部署在别处的 CCX；改网关只会掩盖症状。

### Why not 完全关闭摘要请求的思考？

关闭思考能避免摘要流输出思考字段。但部分提供者的摘要流程依赖思考配置存在，直接关闭可能触发另一类参数错误；`.minimal` 是已验证能在同一批请求上成功完成的最小改动。

## Consequences

收益：长思考后的摘要不再触发流重试，`Reconnecting…` 消失。代价：摘要质量受最小思考强度限制；若上游未来改为独立的摘要思考配置，本补丁需要同步移除，否则会覆盖用户设置。
