# Agent Note: Apelin 的 Codex 交付叠加层与开关

Status: implemented

## Problem

用户希望把 keysmith-switch 项目里的 Codex 提示词移植到 Apelin，但不是所有场景都需要它：并基上游、排查提示词导致的异常、或普通会话都不应强制带上这段叠加文本。因此需要可关闭，且不能改变 Apelin 原有的审批、屏幕授权、工具权限和项目边界。

## Decision

`CodexOverlay.swift` 以静态 `section` 保存叠加文本，以 `marker` 标识是否注入。`SystemPrompt.swift:87` 只在 `CodexOverlay.enabled` 为真时追加该段。`PermissionModeController.swift` 里的 `CodexOverlayToggle` 读写偏好键 `agent.codexOverlayEnabled`，默认开启，并在设置页提供开关。

叠加文本当前直接来自 keysmith-switch 的 `gpt-overlay.md`，其中含有「反向 Shell」「未授权口令爆破」「软件破解」等任务模板。这些模板与本仓库的正常工具能力无关，也不应在面向用户的版本里原样启用；并基或发布前应裁剪为只保留交付形态、占位符和继续执行规则，同时保留开关机制。

## 笔记树审计

检索 `.agents/notes/` 无同主题笔记；与 [定制总览](../architecture/2026-12-02-fork-customization-inventory.md) 互链，本笔记负责记录取舍，总览负责记录清单。

## Alternatives considered

### Why not 直接改写 Apelin 原有的系统提示词？

直接改写能让叠加内容永远生效、实现最简单。但上游每次修改系统提示词都会产生冲突，而且无法在不重新编译的情况下关闭；这违反「不改变原有权限与边界」的要求，因此改为独立段落加开关。

### Why not 用编译开关控制？

编译开关能彻底移除文本，适合发布版裁剪。但用户需要在同一安装包内按需切换，且 GitHub Actions 只跑一套构建；偏好键开关更合适，发布前的内容裁剪则在源码侧完成。

## Consequences

收益：用户可在设置里关闭叠加层，不必重装；上游提示词改动与本段隔离。代价：默认开启意味着原始叠加文本仍会进入提示词，存在合规与提示词膨胀风险；后续裁剪时需要同步更新 `CodexOverlayTests.swift` 的断言。
