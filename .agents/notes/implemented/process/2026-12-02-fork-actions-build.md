# Agent Note: Apelin 只在自有仓库运行 GitHub Actions

Status: implemented

## Problem

用户要求所有修改与构建都在 `XianYuDaXian/Apelin` 完成，不向上游 `owngoal-dev/Apelin` 提 PR。该仓库是 public fork，GitHub 因 fork 用量自动禁用了 workflow，CLI 与权限 API 都无法重新启用，导致 `gh workflow run` 返回 422。

## Decision

在 Chrome 中打开 `https://github.com/XianYuDaXian/Apelin/actions`，通过页面上的「I understand my workflows, go ahead and re-enable them」按钮恢复 fork 的 Actions，随后用 `gh workflow run ci.yml --repo XianYuDaXian/Apelin --ref main` 触发构建。上游 PR #94 已关闭；构建产物只从自有仓库的 Actions artifact 获取。

## 笔记树审计

检索 `.agents/notes/` 无同主题笔记；与 [定制总览](../architecture/2026-12-02-fork-customization-inventory.md) 互链。

## Alternatives considered

### Why not 用 GitHub API 或 `gh workflow enable` 恢复？

API 调用可脚本化，看起来最省事。但 `PUT /actions/permissions`、`enabled=false` 再 `true`、以及 `gh workflow enable` 都试过，均不能清除 fork 级别的禁用标志；页面按钮是唯一可用入口。

### Why not 新建非 fork 镜像仓库跑 CI？

镜像仓库能绕开 fork 限制。但用户明确指定所有操作在 `XianYuDaXian/Apelin` 进行，新建仓库会分散构建产物与提交历史，因此不选。

## Consequences

收益：构建完全落在自有仓库，符合用户要求；CI 失败信息可直接对应本仓库提交。代价：fork 被 GitHub 再次自动禁用时需要重复手动恢复；页面按钮无法用 CLI 自动化。
