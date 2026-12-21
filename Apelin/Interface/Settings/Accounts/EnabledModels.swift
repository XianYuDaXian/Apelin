import ApelinProtocol
import Foundation

extension Notification.Name {
    static let enabledModelsChanged = Notification.Name("wiki.qaq.apelin.enabledModelsChanged")
}

enum EnabledModels {
    static func ids(for provider: AgentProvider) -> Set<String> {
        Set(UserDefaults.standard.stringArray(forKey: "enabledModels.\(provider.rawValue)") ?? [])
    }

    static func save(
        _ models: Set<String>,
        custom: Set<String>,
        hidden: Set<String>,
        reasoningEfforts: [String: [AgentReasoningEffort]]? = nil,
        for provider: AgentProvider,
    ) {
        UserDefaults.standard.set(models.sorted(), forKey: "enabledModels.\(provider.rawValue)")
        UserDefaults.standard.set(custom.sorted(), forKey: "customModels.\(provider.rawValue)")
        UserDefaults.standard.set(hidden.sorted(), forKey: "hiddenModels.\(provider.rawValue)")
        if let reasoningEfforts {
            let options = CustomReasoningEfforts.options
            UserDefaults.standard.set(
                reasoningEfforts.mapValues { efforts in
                    efforts.filter { options.contains($0) }.map(\.rawValue)
                },
                forKey: "modelReasoningEfforts.\(provider.rawValue)",
            )
        }
        NotificationCenter.default.post(name: .enabledModelsChanged, object: nil)
    }

    static func remove(for provider: AgentProvider) {
        forget(provider.rawValue)
        NotificationCenter.default.post(name: .enabledModelsChanged, object: nil)
    }

    private static func forget(_ name: String, in defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: "enabledModels.\(name)")
        defaults.removeObject(forKey: "customModels.\(name)")
        defaults.removeObject(forKey: "hiddenModels.\(name)")
        ModelLimitsStore.remove(forName: name, in: defaults)
        defaults.removeObject(forKey: "modelReasoningEfforts.\(name)")
        defaults.removeObject(forKey: "modelContextWindows.\(name)")
    }

    static func customIDs(for provider: AgentProvider) -> [String] {
        UserDefaults.standard.stringArray(forKey: "customModels.\(provider.rawValue)") ?? []
    }

    static func hiddenIDs(for provider: AgentProvider) -> Set<String> {
        Set(UserDefaults.standard.stringArray(forKey: "hiddenModels.\(provider.rawValue)") ?? [])
    }

    static func reasoningEffortOverrides(for provider: AgentProvider, in defaults: UserDefaults = .standard) -> [String: [AgentReasoningEffort]] {
        let stored = defaults.dictionary(forKey: "modelReasoningEfforts.\(provider.rawValue)") ?? [:]
        let options = CustomReasoningEfforts.options(in: defaults)
        return stored.compactMapValues { value in
            guard let values = value as? [String] else { return nil }
            return options.filter { values.contains($0.rawValue) }
        }
    }

    static func reasoningEfforts(
        for model: String,
        in account: AgentAccount,
        limits: AgentModelLimits? = nil,
        in defaults: UserDefaults = .standard,
    ) -> [AgentReasoningEffort] {
        if account.isAPIKeyAccount, let override = reasoningEffortOverrides(for: account.provider, in: defaults)[model] {
            return override
        }
        return ComposerModelSelection.supportedEfforts(for: model, in: account, limits: limits)
    }

    static func forgetRetiredProviders(in defaults: UserDefaults = .standard) {
        for name in Set(AgentProvider.retired.map(\.name)) {
            forget(name, in: defaults)
        }
        ComposerModelSelection.forgetRetiredProvider(in: defaults)
    }

    static func accounts(from accounts: [AgentAccount]) -> [AgentAccount] {
        accounts.compactMap { account in
            guard account.signedIn else { return nil }
            var enabled = account
            if account.isAPIKeyAccount {
                enabled.reasoningEfforts = (account.reasoningEfforts ?? [:]).merging(
                    reasoningEffortOverrides(for: account.provider),
                    uniquingKeysWith: { _, override in override },
                )
            }
            let ids = ids(for: account.provider).subtracting(hiddenIDs(for: account.provider))
            enabled.models = account.isAPIKeyAccount ? ids.sorted() : (account.models ?? []).filter { ids.contains($0) }
            return enabled.models?.isEmpty == false ? enabled : nil
        }
    }
}
