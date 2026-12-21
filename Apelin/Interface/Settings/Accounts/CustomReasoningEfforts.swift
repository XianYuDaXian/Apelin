import ApelinProtocol
import Foundation

extension AgentReasoningEffort {
    var localizedTitle: String {
        switch rawValue {
        case "off": String(localized: "Off")
        case "minimal": String(localized: "Minimal")
        case "low": String(localized: "Low")
        case "medium": String(localized: "Medium")
        case "high": String(localized: "High")
        case "xhigh": String(localized: "Extra High")
        case "max": String(localized: "Maximum")
        default: rawValue
        }
    }
}

/// 用户自定义推理强度及其在候选列表中的位置。
enum CustomReasoningEfforts {
    static let positionChanged = Notification.Name("wiki.qaq.apelin.customReasoningEffortsChanged")

    private static let valuesKey = "agent.customReasoningEfforts"
    private static let positionKey = "agent.customReasoningPosition"
    static let positionFirst = "first"
    static let positionLast = "last"

    static var all: [AgentReasoningEffort] {
        all(in: .standard)
    }

    static func all(in defaults: UserDefaults) -> [AgentReasoningEffort] {
        let rawValues = defaults.stringArray(forKey: valuesKey) ?? []
        let values = rawValues
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .map(AgentReasoningEffort.init(rawValue:))
        return AgentReasoningEffort.ordered(values, customFirst: false)
            .filter(\.isCustom)
    }

    static var position: String {
        position(in: .standard)
    }

    static func position(in defaults: UserDefaults) -> String {
        defaults.string(forKey: positionKey) == positionFirst ? positionFirst : positionLast
    }

    /// 内置强度与自定义强度合并后的完整候选列表。
    static var options: [AgentReasoningEffort] {
        options(in: .standard)
    }

    static func options(in defaults: UserDefaults) -> [AgentReasoningEffort] {
        AgentReasoningEffort.ordered(
            AgentReasoningEffort.knownCases + all(in: defaults),
            customFirst: position(in: defaults) == positionFirst,
        )
    }

    @discardableResult
    static func add(_ rawValue: String, in defaults: UserDefaults = .standard) -> Bool {
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let effort = AgentReasoningEffort(rawValue: trimmed)
        let existing = all(in: defaults)
        guard !trimmed.isEmpty,
              trimmed.count <= 64,
              !trimmed.contains(where: \.isWhitespace),
              effort.isCustom,
              !existing.contains(effort)
        else { return false }
        defaults.set(existing.map(\.rawValue) + [trimmed], forKey: valuesKey)
        notify()
        return true
    }

    @discardableResult
    static func remove(_ effort: AgentReasoningEffort, in defaults: UserDefaults = .standard) -> Bool {
        let existing = all(in: defaults)
        let updated = existing.filter { $0 != effort }.map(\.rawValue)
        guard updated.count != existing.count else { return false }
        defaults.set(updated, forKey: valuesKey)
        notify()
        return true
    }

    static func setPosition(_ value: String, in defaults: UserDefaults = .standard) {
        defaults.set(value == positionFirst ? positionFirst : positionLast, forKey: positionKey)
        notify()
    }

    private static func notify() {
        NotificationCenter.default.post(name: positionChanged, object: nil)
        NotificationCenter.default.post(name: .enabledModelsChanged, object: nil)
    }
}
