import ApelinCore
import ApelinProtocol
import Foundation

extension Notification.Name {
    static let enabledModelsChanged = Notification.Name("wiki.qaq.apelin.enabledModelsChanged")
}

enum EnabledModels {
    private static var observers: [NSObjectProtocol] = []
    private static let syncQueue = DispatchQueue(label: "wiki.qaq.apelin.model-settings-sync", qos: .utility)

    static var allProviders: [AgentProvider] {
        AgentProvider.allCases + AgentProvider.endpointNumbers.map(AgentProvider.openAICompatibleEndpoint)
    }

    static func ids(for provider: AgentProvider, in defaults: UserDefaults = .standard) -> Set<String> {
        Set(defaults.stringArray(forKey: "enabledModels.\(provider.rawValue)") ?? [])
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
        LiveModelLevels.remove(forName: name, in: defaults)
        ModelLimitsStore.remove(forName: name, in: defaults)
        defaults.removeObject(forKey: "modelReasoningEfforts.\(name)")
        defaults.removeObject(forKey: "modelContextWindows.\(name)")
    }

    static func customIDs(for provider: AgentProvider, in defaults: UserDefaults = .standard) -> [String] {
        defaults.stringArray(forKey: "customModels.\(provider.rawValue)") ?? []
    }

    static func hiddenIDs(for provider: AgentProvider, in defaults: UserDefaults = .standard) -> Set<String> {
        Set(defaults.stringArray(forKey: "hiddenModels.\(provider.rawValue)") ?? [])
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

    static func catalogState(in defaults: UserDefaults = .standard) -> ModelCatalogPreferences.State {
        var providers: [String: ModelCatalogPreferences.ProviderState] = [:]
        for provider in allProviders {
            let enabled = ids(for: provider, in: defaults).subtracting(hiddenIDs(for: provider, in: defaults)).sorted()
            var limits: [String: AgentModelLimits] = [:]
            var efforts: [String: [AgentReasoningEffort]] = [:]
            for model in enabled {
                if let customLimits = ModelLimitsStore.limits(for: provider, model: model, in: defaults) {
                    limits[model] = customLimits
                }
                if let live = LiveModelLevels.efforts(for: provider, model: model, in: defaults) {
                    efforts[model] = live
                }
            }
            if !enabled.isEmpty || !limits.isEmpty || !efforts.isEmpty {
                providers[provider.rawValue] = ModelCatalogPreferences.ProviderState(
                    enabledModels: enabled,
                    limits: limits.isEmpty ? nil : limits,
                    reasoningEfforts: efforts.isEmpty ? nil : efforts,
                )
            }
        }
        return ModelCatalogPreferences.State(providers: providers)
    }

    static func syncToDisk(in defaults: UserDefaults = .standard, dataRoot: URL) {
        let state = catalogState(in: defaults)
        try? ModelCatalogPreferences.save(state, in: dataRoot)
    }

    static func startSyncing(dataRoot: URL) {
        guard observers.isEmpty else { return }
        let schedule = {
            let state = catalogState(in: .standard)
            syncQueue.async { try? ModelCatalogPreferences.save(state, in: dataRoot) }
        }
        schedule()
        let center = NotificationCenter.default
        observers = [
            center.addObserver(forName: .enabledModelsChanged, object: nil, queue: .main) { _ in schedule() },
            center.addObserver(forName: ModelLimitsStore.didChangeNotification, object: nil, queue: .main) { _ in schedule() },
        ]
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
