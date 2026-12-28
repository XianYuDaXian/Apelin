# Agent Note: Apelin 自有分支定制总览与并基核对清单

Status: implemented

## Problem

本仓库从 `owngoal-dev/Apelin` 分叉后，先后合入 v0.3.2、v0.3.4、v0.4.7、v0.4.12，又叠加了提示词开关、自定义推理强度、会话重试与摘要修复。后续继续并基时，单靠 `git diff` 无法区分「必须保留的定制」和「上游已吸收的旧实现」，容易把用户实际在用的功能删掉，或把已经被上游取代的旧字段重新带回。

## Decision

在 Apelin 仓库内维护本清单，作为每次并基前的第一入口。当前基线是 `dd00d9e`（v0.4.25 后的主线），定制分支是 `integrate/upstream-0.4.25`。从 `integrate/upstream-0.4.24`（`6cdffb7`）重放六个本地提交，旧分支保持不动。主线新增 Fireworks Nexus 和 PR 检查按上游维护。

并基核对命令：

```powershell
git -C apelin-main log --oneline dd00d9e..HEAD
git -C apelin-main diff --name-status dd00d9e..HEAD
```

### 定制清单（v0.4.25 并基核对结果）

| 功能 | 关键符号与文件 | v0.4.25 状态与保留策略 |
| --- | --- | --- |
| 跨进程 Codex 交付叠加层与开关 | `CodexOverlaySwitch.swift`、`CodexOverlay.swift`、`SystemPrompt.swift`、`AgentHandler.swift`、`AgentApprovals.swift`、`AgentConversationRules.swift`、`AgentWorker.swift`、`AgentPermissions.swift`、`PermissionModeController.swift`、`ChatRuntime.swift`；偏好键 `agent.codexOverlayEnabled`，默认开启 | **保留并接入上游 `agentUpdatePolicy`**：除 open/prompt/regenerate 透传外，切换开关时通过 `agentUpdatePolicy` 实时同步到存活会话及其子会话；文案纳入 `Localizable.xcstrings`。 |
| 任意/自定义推理强度与每模型强度多选 | `AgentReasoningEffort`（`RawRepresentable` 结构体，`knownCases`/`ordered`）、`CustomReasoningEfforts.swift`、`ReasoningEffortPickerController.swift`、`EnabledModels.swift`、`ModelProvidersController.swift`、`ModelActivationController.swift`、`ProviderReasoning`、`AgentReasoningSelection` | **保留并与上游 #91、#121 和 #124 共存**：保留上游 `AgentModelLimits.reasoning`（on/off）开关与 `titleReasoning`；统一由上游 `supportedEfforts` 判断：关闭时隐藏档位，保留 `modelReasoningEfforts.<provider>`；开启时优先采用本地多选，未配置时沿用上游 `LiveModelLevels` 与目录。`ModelCatalogPreferences` 将显式选择与动态档位分开存储，以免子会话过滤用户指定的 minimal 或自定义值。 |
| 一页添加自定义模型 + 保存免探测（保留 Copilot 策略） | `CustomModelFormController.swift`、`ModelActivationController.swift`、`ModelLimitsController.swift`（`TokenLimitField`/`TokenLimitFields`） | **保留**：添加自定义模型在一页完成 ID、上下文窗口、最大输出与思考强度多选（勾选不关闭）；API-key 保存直接写本地列表不探测端点，GitHub Copilot 仍执行 `agentModelActivate` 策略启用。 |
| 上下文窗口与输出上限实际进入每次请求 | `AgentSession.swift`（`LiveModel.set`、`useModel`、`ProviderModelWindow`）、`AgentModelLimits.applied(to:)` | **保留**：确保窗口与输出上限同步写入 `liveModel`，并在 `configure`/`switchModel` 后对下一笔实际请求生效。沿用 `NetworkRecovery.providerStream`，按实际目标模型处理图片和视频帧。 |
| 后台摘要用 `low`、原生压缩跟随会话强度 | `AgentSession.swift`（`liveStreamFn` 非会话请求固定 `.low`、`liveNativeCompaction` 读取会话当前强度并包装上游 `NativeCompactionFallback.compact` + `journal.observingCompaction`）；`CompactionAndLimitsTests.swift` | **保留**：使用 kwwk `b1d09796` 的 `summaryReasoning: .level(.low)`；未标明推理能力的自定义端点保留 low 回退；原生压缩接入上游 `NativeCompactionFallback` 与 `SpentAllowance`。 |
| 运行中切换模型 & 重试上一条回复 | `AppOperation.swift`（`agentRegenerate`/`agentModelSwitch`）、`Operations/Agent.swift`、`Dispatcher.swift`、`AgentHandler.swift`、`AgentSession.swift`、`AgentWorker.swift`、`ChatRuntime.swift`、`ChatStore.swift`、`ChatTranscript.swift`、`ChatMessage.swift`、`ChatMessageRow.swift`、`ChatController.swift` | **保留并与上游消息长按菜单融合**：上游 #124 的子会话选模要求目标空闲；保留主界面手动运行内切换、保留工具结果的重试，统一更新 `modelChanged`、会话元数据和后台会话表，重试沿用该对话的模型；`ChatMessageRow` 使用上游原版，在 `ChatController.messageContextMenu` 中为可重试的最后一条回复添加重试，点击时再次校验会话与消息 ID。 |
| OpenAI Responses HTTP (SSE) 传输选项 | `AgentSignIn.swift`（`AgentResponsesTransport`、`.responsesTransport`）、`ProviderConfiguration.swift`（`ProviderTransport`）、`SignInProviders.swift`（`.openAI` 表单）、`AccountDesk.swift`、`ProviderKeyVerification.swift`、`ProviderKeyFormController.swift`、`AgentProvider+Display.swift` | **保留并与上游 #92/#97/#101 共存**：上游 `apiFormat` 仅针对 `openAICompatible`（Chat Completions vs Responses，固定无 WebSocket）；本地 `responsesTransport` 针对 `.openAI` 账户的 SSE/WebSocket/Auto 传输选择，两者互补共存。 |
| 外部文件共享进入输入框 | `SampleInbox.swift`、`AppDelegate.swift`、`RootInterfaceController.swift`、`ChatController.swift`、`Info.plist`（`Any File`）、`Tests/AppHarness/SampleInboxTests.swift` | **保留**：上游已支持视频附加与抽帧，仍未支持从 Filza/Files 共享任意文件到输入框；测试并入 `Scripts/run-host-tests.sh` `app-harness`。 |
| 自有仓库构建流程 | `XianYuDaXian/Apelin` 的 Actions，不向上游 `owngoal-dev/Apelin` 提 PR | **保留**，详见 [fork-actions-build](../process/2026-12-02-fork-actions-build.md)。 |
| 历史旧字段/过时键清理 | 旧 `Localizable.xcstrings` 中 13 个已废弃/含 `·` 的 0.3.x 遗留键、旧 `AGENTS.md` 长文 | **改用上游**：不再携带 0.3.x 遗留翻译键与旧 `AGENTS.md`，仅保留当前分支实际使用的 17 个本地化键（全部 12 语种齐全，无 `stale` 与 `·`）。 |

### 当前验证状态

Windows 可校验源码、翻译、plist 和 Swift 语法差异。路径按 POSIX 规范传入检查器，InfoPlist.strings 使用本地解析替代 plutil。CoreGlyphs、Swift 编译、`make harness` 与 iOS 打包需 macOS / GitHub Actions 验证。上游自 v0.4.22 起由 icli 加载守护进程，安装包依赖 `com.icli.icli (>= 1.2.0)`。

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
