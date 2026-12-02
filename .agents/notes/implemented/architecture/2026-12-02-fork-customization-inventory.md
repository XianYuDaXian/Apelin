# Agent Note: Apelin 自有分支定制总览与并基核对清单

Status: implemented

## Problem

本仓库从 `owngoal-dev/Apelin` 分叉后，先后合入 v0.3.2、v0.3.4、v0.4.7、v0.4.12，又叠加了提示词开关、自定义推理强度、会话重试与摘要修复。后续继续并基时，单靠 `git diff` 无法区分「必须保留的定制」和「上游已吸收的旧实现」，容易把用户实际在用的功能删掉，或把已经被上游取代的旧字段重新带回。

## Decision

在 Apelin 仓库内维护本清单，作为每次并基前的第一入口。基线是 `upstream/main`（本地工作树指向 0.4.12 的 `768c3a2`），定制分支是 `integrate/upstream-0.4.12`，当前 HEAD 为 `acb4fd4`。

并基核对命令：

```powershell
git -C apelin-main log --oneline upstream/main..HEAD
git -C apelin-main diff --name-status upstream/main..HEAD
```

### 定制清单

| 功能 | 关键符号与文件 | 并基时的保留建议 |
| --- | --- | --- |
| Codex 交付叠加层与开关 | `Packages/ApelinAgent/Sources/ApelinAgent/Session/CodexOverlay.swift`、`SystemPrompt.swift:87`、`Apelin/Interface/Settings/PermissionModeController.swift:5,52,164`；偏好键 `agent.codexOverlayEnabled`，默认开启 | 保留开关机制；叠加文本原始内容含不宜直接发布的任务模板，并基时应先裁剪，详见 [codex-overlay-toggle](../feature/2026-11-16-codex-overlay-toggle.md) |
| 自定义推理强度 | `Packages/ApelinKit/Sources/ApelinProtocol/Operations/Agent.swift:340` 起（`AgentReasoningEffort` 为 `RawRepresentable` 结构，支持任意字符串与 `ordered`）、`Apelin/Interface/Settings/Accounts/CustomReasoningEfforts.swift`、模型激活与设置页 | 保留；若上游已支持任意强度值，则迁移偏好键后删除本地实现，详见 [custom-reasoning-efforts](../feature/2026-11-17-custom-reasoning-efforts.md) |
| 模型上下文与输出限制 | `AgentModelLimits.swift`；0.4.12 后请求字段统一为 `modelLimits`（`Agent.swift:427,527,615,643`） | 以上游 `modelLimits` 为准；工作树里旧 `contextWindow` 测试断言已适配但尚未提交验证，不应重新引入旧字段 |
| 摘要请求固定最小思考强度 | `Packages/ApelinAgent/Sources/ApelinAgent/Session/AgentSession.swift:296` 起的 `liveStreamFn`、`:403`、`:779` 原生压缩路径；`CompactionTests.swift` | 保留，直到上游原生处理摘要流；详见 [compaction-summary](../bug-fix/2026-12-02-compaction-summary-minimal-reasoning.md) |
| 会话重试、运行中模型切换、 Responses HTTP 流 | `AppOperation.swift`、`Operations/Agent.swift`、`AgentWorker.swift`、`ChatRuntime.swift`、`ResponsesTransportTests.swift` | 按符号核对；上游 0.4.12 已吸收部分 regenerate 行为，只保留分叉特有的运行内切换与重试语义 |
| 自有仓库构建流程 | `XianYuDaXian/Apelin` 的 Actions（`main`、`integrate/upstream-0.4.12`），上游 PR #94 已关闭 | 保留；不要向 `owngoal-dev/Apelin` 提 PR，详见 [fork-actions-build](../process/2026-12-02-fork-actions-build.md) |
| 本地化、共享文件、机械适配 | `Localizable.xcstrings`、`SampleInbox.swift`、`Info.plist`、`Makefile` 等 | 不做决策记录；按 `git diff` 逐项确认即可 |

### 当前验证状态

Actions run `46815446551`：`Old iOS runtime` 成功；`Host tests` 因旧 `contextWindow` 断言编译失败；打包 job 曾处于进行中。本地已把 `ApelinProtocolTests.swift` 的断言改为 `modelLimits`，尚未推送，也未获得 CI 验证。

## 笔记树审计

首次建立 `.agents/notes/`，以 `rg --hidden --glob '!.agents/notes/archived/**' 'Codex|推理强度|摘要|Actions' .agents/notes/` 检索，无命中；没有需要分类或互链的既有笔记。`docs/superpowers/plans/2026-11-17-custom-reasoning-efforts.md` 是施工计划，不作为决策笔记改动。

## Alternatives considered

### Why not 在 workspace 根目录写一份合并文档？

一份文档能一次看完所有改动，这是它最强的理由。但两个项目的上游、包管理、构建与分支策略完全不同，并基操作按仓库执行；混写会让核对者把 Eta 的 Kotlin 符号误认为 Apelin 的需求，撤销时也无法按仓库独立回滚。

### Why not 把清单写进 AGENTS.md？

AGENTS.md 是每次会话都会读取的入口，可见性最好。但它是上游维护的规则文件，每次并基必然冲突；本清单需要按生命周期和类别归档、并能被脚本校验，放在 AGENTS.md 里做不到。

### Why not 复用 docs/superpowers 的计划文档？

现有计划文档已经详细记录了自定义推理强度的施工过程。但计划文档描述的是「怎么做」，不是「并基时保留什么、删什么」，缺少备选方案与后果，也没有覆盖提示词开关和摘要修复，因此不能替代本清单。

## Consequences

收益：并基时能从一份按仓库维护的清单快速判断哪些改动仍有效，减少误删用户功能。代价：每次新增定制都要同步更新清单，且清单可能与代码漂移；核对命令输出仍然很多，需要配合关键符号搜索。后续若上游原生支持任意推理强度或摘要流，应把对应行标记为「已吸收」并更新到链接的专项笔记。
