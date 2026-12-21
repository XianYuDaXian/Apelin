# Agent Note: Apelin 的自定义推理强度

Status: implemented

## Problem

部分模型网关接受的思考强度并不在常见的 `low/medium/high` 集合里；只提供内置枚举会阻止用户按网关实际支持的值配置。同时，自定义值需要同步进入每个模型的候选列表，并能放在列表开头或末尾。

## Decision

`AgentReasoningEffort` 从固定枚举改为 `RawRepresentable` 结构，保留已知值的同时允许任意字符串。`AgentReasoningEffort.ordered(values, customFirst:)` 负责把自定义值按用户选择的位置合并到内置值；`CustomReasoningEfforts.swift` 用 `agent.customReasoningEfforts` 保存值、用通知 `wiki.qaq.apelin.customReasoningEffortsChanged` 广播变更。设置页与模型列表读取同一份候选，避免两处配置漂移。

## 笔记树审计

检索 `.agents/notes/` 无同主题笔记；与 [定制总览](../architecture/2026-12-02-fork-customization-inventory.md) 互链。已有的 `docs/superpowers/specs/2026-11-17-custom-reasoning-efforts-design.md` 记录设计过程，不修改。

## Alternatives considered

### Why not 扩展上游枚举、只增加几个固定档位？

扩展枚举改动最小、类型最安全。但它只能覆盖提交时已知的网关取值，遇到新值仍需改代码发版，无法满足「任意值」目标。

### Why not 把自定义值只存在每个模型上？

按模型存储能精确控制单模型能力。但用户反馈要求「同步到每个模型思考列表里的可选项」，逐模型维护会重复输入且容易遗漏，因此采用全局列表加模型级启用的组合。

## Consequences

收益：任意网关强度值可配置，列表位置可控。代价：`AgentReasoningEffort` 不再是枚举，所有 `switch` 必须改为按 `rawValue` 或 `knownCases` 判断，合并上游时需要逐处检查；无效字符串会被原样透传到网关，排错成本上升。
